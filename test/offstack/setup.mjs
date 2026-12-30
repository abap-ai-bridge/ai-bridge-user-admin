// Called by the transpiled code before the first test: ABAP SQL runs against SQLite in memory.
import { SQLiteDatabaseClient } from "@abaplint/database-sqlite";

export async function setup(abap, schemas, insert) {
  const client = new SQLiteDatabaseClient();
  abap.context.databaseConnections["DEFAULT"] = client;
  await client.connect();
  await client.execute(schemas.sqlite);
  await client.execute(insert);
}
