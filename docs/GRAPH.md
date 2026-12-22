# Scam-pattern graph

`scamshield/graph.py` links each **scam type** to the **tactics** (scam-tactic rules) and
**link signals** (lookalike domain, brand misuse…) seen in its labelled messages:

```
(:ScamType {name: "Digital arrest"}) -[:USES {weight: 0.95}]-> (:Tactic {id: "stay_on_call"})
```

`weight` is the share of that type's messages where the tactic appears. The API's `/analyze`
returns `scam_types`: the closest types by cosine similarity between the message's tactics and
each type's profile, with the tactics they share.

## Build and evaluate

```bash
.venv/Scripts/python -m scripts.build_graph     # models/scam_graph.json + reports/graph_metrics.json
```

Held-out-template accuracy on synthetic data (22 Dec 2026): top-1 0.82, top-2 0.86, no type named for 3%.
Re-run after adding real messages; synthetic numbers are not real-world accuracy.

## Explore in Neo4j

```bash
docker compose up -d neo4j                      # http://localhost:7474 (neo4j / scamshield-dev)
.venv/Scripts/python -m pip install neo4j
.venv/Scripts/python scripts/load_neo4j.py
```

Example Cypher queries:

```cypher
// The whole graph
MATCH (s:ScamType)-[u:USES]->(t:Tactic) RETURN s, u, t;

// Tactics shared by the most scam types: the best warning signs to teach people
MATCH (s:ScamType)-[:USES]->(t:Tactic)
RETURN t.id, t.description, count(s) AS scam_types ORDER BY scam_types DESC;

// Which scam types use both secrecy and pressure to stay on the call?
MATCH (s:ScamType)-[:USES]->(:Tactic {id: "secrecy"}), (s)-[:USES]->(:Tactic {id: "stay_on_call"})
RETURN s.name, s.name_ta;

// Scam types that look alike (share at least two tactics)
MATCH (a:ScamType)-[:USES]->(t:Tactic)<-[:USES]-(b:ScamType) WHERE a.id < b.id
WITH a, b, collect(t.id) AS shared WHERE size(shared) >= 2
RETURN a.name, b.name, shared;
```
