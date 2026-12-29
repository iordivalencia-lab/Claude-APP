import { test } from "node:test";
import assert from "node:assert/strict";
import { resolveTab, visibleModules } from "../src/features/store-tablet/navigation.ts";

test("staff no ve módulos de gestión, ni escribiendo la dirección", () => {
  assert.ok(!visibleModules("staff").some((m) => m.id === "sales"));
  assert.equal(resolveTab("sales", "staff"), "dashboard");
});
test("propietario y administrador sí", () => {
  assert.equal(resolveTab("sales", "owner"), "sales");
  assert.equal(resolveTab("settings", "admin"), "settings");
});
test("dirección desconocida o vacía muestra el resumen", () => {
  assert.equal(resolveTab("nada", "owner"), "dashboard");
  assert.equal(resolveTab(undefined, "staff"), "dashboard");
});
