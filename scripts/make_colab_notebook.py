"""Generate notebooks/finetune_colab.ipynb (run it on Google Colab with a free T4 GPU).

Also writes dist/scamshield_colab.zip: the package plus data, to upload to Colab.
"""
from __future__ import annotations

import json
import zipfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]

CELLS = [
    ("md", """# ScamShield: fine-tune a multilingual transformer

Runs on **Google Colab** (Runtime > Change runtime type > **T4 GPU**).

1. On your PC run `python scripts/make_colab_notebook.py`. It creates `dist/scamshield_colab.zip`.
2. Run the cells below in order and upload that zip when asked.

Two models are compared with the TF-IDF baseline **on the same held-out templates**:

| Model | Why |
|---|---|
| `google/muril-base-cased` | Built for Indian languages: the accuracy ceiling (too big for a phone) |
| `sentence-transformers/paraphrase-multilingual-MiniLM-L12-v2` | Small enough for the phone after ONNX int8 export |

Note: `data/real/*.csv` in the zip may contain personal messages. Only upload to your own Colab session."""),
    ("code", "!pip -q install transformers onnx onnxruntime onnxscript scikit-learn pandas"),
    ("code", """from google.colab import files
uploaded = files.upload()  # choose dist/scamshield_colab.zip
!unzip -oq scamshield_colab.zip -d /content/ss && ls /content/ss"""),
    ("code", """import sys, glob, time, os
sys.path.insert(0, '/content/ss')
import numpy as np, pandas as pd, torch
from sklearn.model_selection import StratifiedGroupKFold
from sklearn.metrics import precision_recall_fscore_support
from scamshield.normalize import normalize
from scamshield import model as baseline

def read_folder(pattern, prefix):
    frames = []
    for path in sorted(glob.glob(pattern)):
        df = pd.read_csv(path)
        df['template_id'] = [f'{prefix}_{os.path.basename(path)}_{i}' for i in range(len(df))]
        frames.append(df)
    return pd.concat(frames, ignore_index=True) if frames else pd.DataFrame()

seed = pd.read_csv('/content/ss/data/processed/seed.csv')
generated = read_folder('/content/ss/data/generated/*.csv', 'gen')   # AI-written: training only
real = read_folder('/content/ss/data/real/*.csv', 'real')

if len(real):
    # Same split as scripts/train_baseline.py: accuracy is measured ONLY on held-out real messages.
    real_train, test = baseline.real_holdout_split(real)
    train = pd.concat([seed, generated, real_train], ignore_index=True)
    print('Test = held-out REAL messages only')
else:
    # No real data yet: fall back to held-out synthetic templates (not a real-world number).
    data = pd.concat([seed, generated], ignore_index=True)
    data['y'] = (data['label'] == 'scam').astype(int)
    cv = StratifiedGroupKFold(n_splits=5, shuffle=True, random_state=42)
    tr, te = next(cv.split(data['text'], data['y'], data['template_id']))
    train, test = data.iloc[tr], data.iloc[te]
    print('No real data: test = unseen synthetic templates (NOT a real-world number)')
train, test = train.reset_index(drop=True).copy(), test.reset_index(drop=True).copy()
for d in (train, test):
    d['y'] = (d['label'] == 'scam').astype(int)
    d['norm'] = d['text'].map(normalize)
print(len(train), 'train /', len(test), 'test', dict(test['label'].value_counts()))
print('GPU:', torch.cuda.get_device_name(0) if torch.cuda.is_available() else 'none: switch the runtime to T4 GPU')"""),
    ("code", """def scores(y_true, y_pred, langs):
    out = {}
    for name, mask in [('all', np.ones(len(y_true), bool))] + [(l, langs == l) for l in ('en', 'ta', 'tanglish')]:
        if mask.sum() == 0:
            continue
        p, r, f, _ = precision_recall_fscore_support(y_true[mask], y_pred[mask], average='binary', zero_division=0)
        out[name] = round(f, 3) if name != 'all' else {'precision': round(p, 3), 'recall': round(r, 3), 'f1': round(f, 3)}
    return out

results = {}
pipe = baseline.train(train)
results['tfidf_baseline'] = scores(test['y'].values, pipe.predict(test['text'].tolist()), test['lang'].values)
results"""),
    ("code", """from torch.utils.data import DataLoader
from transformers import AutoTokenizer, AutoModelForSequenceClassification, get_linear_schedule_with_warmup

def finetune(model_name, epochs=4, lr=3e-5, batch_size=16, max_len=128, seed=42):
    torch.manual_seed(seed)
    device = 'cuda' if torch.cuda.is_available() else 'cpu'
    tok = AutoTokenizer.from_pretrained(model_name)
    model = AutoModelForSequenceClassification.from_pretrained(model_name, num_labels=2).to(device)

    def batches(df, shuffle):
        idx = list(range(len(df)))
        return DataLoader(idx, batch_size=batch_size, shuffle=shuffle,
                          collate_fn=lambda ids: (tok(df['norm'].iloc[ids].tolist(), truncation=True, max_length=max_len,
                                                      padding=True, return_tensors='pt'),
                                                  torch.tensor(df['y'].iloc[ids].values)))
    train_dl = batches(train, True)
    opt = torch.optim.AdamW(model.parameters(), lr=lr, weight_decay=0.01)
    sched = get_linear_schedule_with_warmup(opt, int(0.1 * epochs * len(train_dl)), epochs * len(train_dl))
    # Balance classes like class_weight='balanced' in the baseline.
    counts = np.bincount(train['y'], minlength=2)
    loss_fn = torch.nn.CrossEntropyLoss(weight=torch.tensor(len(train) / (2 * counts), dtype=torch.float, device=device))

    for epoch in range(epochs):
        model.train(); total = 0.0
        for enc, y in train_dl:
            enc, y = enc.to(device), y.to(device)
            loss = loss_fn(model(**enc).logits, y)
            loss.backward(); torch.nn.utils.clip_grad_norm_(model.parameters(), 1.0)
            opt.step(); sched.step(); opt.zero_grad(); total += loss.item()
        print(f'{model_name} epoch {epoch + 1}: loss {total / len(train_dl):.4f}')

    model.eval(); preds = []
    with torch.no_grad():
        for enc, _ in batches(test, False):
            preds += model(**enc.to(device)).logits.argmax(-1).tolist()
    return model, tok, scores(test['y'].values, np.array(preds), test['lang'].values)"""),
    ("code", """muril, muril_tok, results['muril_base'] = finetune('google/muril-base-cased', lr=3e-5)
results['muril_base']"""),
    ("code", """MINILM = 'sentence-transformers/paraphrase-multilingual-MiniLM-L12-v2'
minilm, minilm_tok, results['multilingual_minilm'] = finetune(MINILM, lr=5e-5, epochs=5)
pd.DataFrame({k: {'precision': v['all']['precision'], 'recall': v['all']['recall'], 'f1': v['all']['f1'],
                  'f1_en': v.get('en'), 'f1_ta': v.get('ta'), 'f1_tanglish': v.get('tanglish')}
              for k, v in results.items()}).T"""),
    ("md", """## Export the small model for the phone (ONNX, int8)

The fp32 export is compressed with dynamic int8 quantisation. The cell then checks that
the compressed model still agrees with PyTorch, and measures size and CPU speed."""),
    ("code", """import onnxruntime as ort
from onnxruntime.quantization import quantize_dynamic, QuantType

os.makedirs('export', exist_ok=True)
minilm.to('cpu').eval()
sample = minilm_tok(['sample text <url>'], return_tensors='pt')
args = (sample['input_ids'], sample['attention_mask'])
kwargs = dict(input_names=['input_ids', 'attention_mask'], output_names=['logits'], opset_version=17,
              dynamic_axes={'input_ids': {0: 'batch', 1: 'seq'}, 'attention_mask': {0: 'batch', 1: 'seq'}})

class Wrapper(torch.nn.Module):
    def __init__(self, m): super().__init__(); self.m = m
    def forward(self, input_ids, attention_mask): return self.m(input_ids=input_ids, attention_mask=attention_mask).logits

try:
    torch.onnx.export(Wrapper(minilm), args, 'export/minilm_fp32.onnx', dynamo=False, **kwargs)
except TypeError:  # older torch without the dynamo argument
    torch.onnx.export(Wrapper(minilm), args, 'export/minilm_fp32.onnx', **kwargs)
quantize_dynamic('export/minilm_fp32.onnx', 'export/minilm_int8.onnx', weight_type=QuantType.QInt8)
minilm_tok.save_pretrained('export/tokenizer')
for f in ('minilm_fp32.onnx', 'minilm_int8.onnx'):
    print(f, round(os.path.getsize(f'export/{f}') / 1e6, 1), 'MB')"""),
    ("code", """sess = ort.InferenceSession('export/minilm_int8.onnx', providers=['CPUExecutionProvider'])
agree, times, int8_preds = 0, [], []
with torch.no_grad():
    for text in test['norm']:
        enc = minilm_tok([text], truncation=True, max_length=128, return_tensors='np')
        t0 = time.perf_counter()
        logits = sess.run(['logits'], {'input_ids': enc['input_ids'], 'attention_mask': enc['attention_mask']})[0]
        times.append((time.perf_counter() - t0) * 1000)
        torch_pred = minilm(**minilm_tok([text], truncation=True, max_length=128, return_tensors='pt')).logits.argmax(-1).item()
        int8_preds.append(int(logits.argmax(-1)[0])); agree += int8_preds[-1] == torch_pred
results['minilm_int8_onnx'] = scores(test['y'].values, np.array(int8_preds), test['lang'].values)
print(f'int8 agrees with PyTorch on {agree}/{len(test)} messages')
print(f'CPU latency (Colab, not a phone): median {np.median(times):.1f} ms')
results['minilm_int8_onnx']"""),
    ("code", """import json, shutil
json.dump(results, open('export/results.json', 'w'), indent=2)
shutil.make_archive('scamshield_minilm_export', 'zip', 'export')
files.download('scamshield_minilm_export.zip')"""),
]


def build_notebook() -> dict:
    cells = []
    for kind, src in CELLS:
        lines = src.splitlines(keepends=True)
        if kind == "md":
            cells.append({"cell_type": "markdown", "metadata": {}, "source": lines})
        else:
            cells.append({"cell_type": "code", "metadata": {}, "execution_count": None, "outputs": [], "source": lines})
    return {
        "cells": cells,
        "metadata": {"accelerator": "GPU", "colab": {"provenance": []},
                     "kernelspec": {"name": "python3", "display_name": "Python 3"}},
        "nbformat": 4, "nbformat_minor": 5,
    }


def check_syntax() -> None:
    for kind, src in CELLS:
        if kind == "code":
            code = "\n".join(l for l in src.splitlines() if not l.lstrip().startswith("!"))
            compile(code, "<cell>", "exec")


def build_script() -> str:
    """The same cells as a plain script, for a CPU run on GitHub Actions (.github/workflows/finetune.yml)."""
    out = ['"""Generated by scripts/make_colab_notebook.py from the Colab cells. Do not edit by hand."""',
           "import os, json", "ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))",
           "FAST = bool(os.environ.get('FAST'))  # smoke test: small sample, 1 epoch"]
    for kind, src in CELLS:
        if kind != "code" or src.startswith("!pip") or "files.upload" in src:
            continue
        src = src.replace("'/content/ss/", "ROOT + '/").replace("'/content/ss'", "ROOT")
        src = src.replace("files.download('scamshield_minilm_export.zip')", "print(json.dumps(results, indent=2))")
        src = src.replace("print(len(train), 'train /'",
                          "if FAST: train = train.sample(min(240, len(train)), random_state=0).reset_index(drop=True); "
                          "test = test.sample(min(120, len(test)), random_state=0).reset_index(drop=True)\n"
                          "print(len(train), 'train /'")
        src = src.replace("    for epoch in range(epochs):", "    for epoch in range(1 if FAST else epochs):")
        out.append(src)
    return "\n\n".join(out) + "\n"


def build_bundle(path: Path) -> int:
    path.parent.mkdir(parents=True, exist_ok=True)
    n = 0
    with zipfile.ZipFile(path, "w", zipfile.ZIP_DEFLATED) as z:
        for f in sorted((ROOT / "scamshield").glob("*.py")):
            z.write(f, f"scamshield/{f.name}"); n += 1
        z.write(ROOT / "data" / "processed" / "seed.csv", "data/processed/seed.csv"); n += 1
        for f in sorted((ROOT / "data" / "generated").glob("*.csv")):
            z.write(f, f"data/generated/{f.name}"); n += 1
        for f in sorted((ROOT / "data" / "real").glob("*.csv")):
            z.write(f, f"data/real/{f.name}"); n += 1
    return n


if __name__ == "__main__":
    check_syntax()
    nb_path = ROOT / "notebooks" / "finetune_colab.ipynb"
    nb_path.parent.mkdir(exist_ok=True)
    nb_path.write_text(json.dumps(build_notebook(), indent=1), encoding="utf-8")
    (ROOT / "scripts" / "finetune_ci.py").write_text(build_script(), encoding="utf-8")
    n = build_bundle(ROOT / "dist" / "scamshield_colab.zip")
    print(f"Wrote {nb_path}\nWrote dist/scamshield_colab.zip ({n} files)")
