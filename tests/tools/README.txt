Rebuilding RouteLite's quest data from a newer QuestieDB (Forever):
  python3 -I tools/build.py <path to the QuestieDB folder> <path to the RouteLite folder>
It reads QuestieDB_Forever.toc (base64 + CBOR) and the Forever correction and support files as data; it runs none of
QuestieDB's Lua. Then run the tests (test_034.py checks the data).
