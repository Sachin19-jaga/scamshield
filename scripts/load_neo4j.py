"""Load models/scam_graph.json into Neo4j for exploring and demos.

Start Neo4j first:   docker compose up -d neo4j      (browser: http://localhost:7474)
Then run:            .venv/Scripts/python scripts/load_neo4j.py

Connection settings come from NEO4J_URI, NEO4J_USER and NEO4J_PASSWORD
(defaults match docker-compose.yml). Example queries are in docs/GRAPH.md.
"""
from __future__ import annotations

import json
import os
from pathlib import Path

from neo4j import GraphDatabase

ROOT = Path(__file__).resolve().parents[1]


def main() -> None:
    graph = json.loads((ROOT / "models" / "scam_graph.json").read_text(encoding="utf-8"))
    uri = os.environ.get("NEO4J_URI", "bolt://localhost:7687")
    auth = (os.environ.get("NEO4J_USER", "neo4j"), os.environ.get("NEO4J_PASSWORD", "scamshield-dev"))

    types = [{"id": k, **v} for k, v in graph["types"].items()]
    tactics = [{"id": t, "en": graph["tactic_text"].get(t, {}).get("en", t),
                "ta": graph["tactic_text"].get(t, {}).get("ta", ""),
                "kind": "tactic" if t in graph["tactic_text"] else "link_signal"} for t in graph["tactics"]]

    with GraphDatabase.driver(uri, auth=auth) as driver:
        driver.verify_connectivity()
        with driver.session() as s:
            s.run("MATCH (n) WHERE n:ScamType OR n:Tactic DETACH DELETE n")
            s.run("CREATE CONSTRAINT scam_type_id IF NOT EXISTS FOR (n:ScamType) REQUIRE n.id IS UNIQUE")
            s.run("CREATE CONSTRAINT tactic_id IF NOT EXISTS FOR (n:Tactic) REQUIRE n.id IS UNIQUE")
            s.run("UNWIND $rows AS r MERGE (t:ScamType {id: r.id}) "
                  "SET t.name = r.en, t.name_ta = r.ta, t.messages = r.messages", rows=types)
            s.run("UNWIND $rows AS r MERGE (t:Tactic {id: r.id}) "
                  "SET t.description = r.en, t.description_ta = r.ta, t.kind = r.kind", rows=tactics)
            s.run("UNWIND $rows AS r MATCH (s:ScamType {id: r.type}), (t:Tactic {id: r.tactic}) "
                  "MERGE (s)-[u:USES]->(t) SET u.weight = r.weight", rows=graph["edges"])
            counts = s.run("MATCH (s:ScamType) WITH count(s) AS types "
                           "MATCH (t:Tactic) WITH types, count(t) AS tactics "
                           "MATCH ()-[u:USES]->() RETURN types, tactics, count(u) AS edges").single()
    print(f"Loaded {counts['types']} scam types, {counts['tactics']} tactics, {counts['edges']} USES edges into {uri}")


if __name__ == "__main__":
    main()
