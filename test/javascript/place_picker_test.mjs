import test from "node:test"
import assert from "node:assert/strict"
import { readFile } from "node:fs/promises"
import vm from "node:vm"
import { placeFields, loadGoogleMaps } from "../../app/javascript/controllers/google_maps.js"

const source = await readFile(new URL("../../app/javascript/controllers/place_picker_controller.js", import.meta.url), "utf8")
const controllerModule = new vm.SourceTextModule(source)
await controllerModule.link((specifier) => {
  if (specifier === "@hotwired/stimulus") {
    return new vm.SyntheticModule(["Controller"], function () { this.setExport("Controller", class {}) })
  }
  return new vm.SyntheticModule(["loadGoogleMaps", "placeFields"], function () {
    this.setExport("loadGoogleMaps", loadGoogleMaps)
    this.setExport("placeFields", placeFields)
  })
})
await controllerModule.evaluate()
const PlacePicker = controllerModule.namespace.default

function picker() {
  const instance = new PlacePicker()
  instance.element = { closest: () => null }
  instance.connected = true
  instance.generation = 1
  instance.requestNumber = 0
  instance.pending = false
  for (const field of ["location", "placeId", "latitude", "longitude"]) instance[`${field}Target`] = { value: "" }
  instance.selectionTarget = { textContent: "" }
  instance.statusTarget = { textContent: "", classList: { toggle() {} }, focus() {} }
  instance.map = { setCenter() {}, setZoom() {} }
  instance.marker = { setCenter() {} }
  return instance
}

function place(id, fetchFields = async () => {}) {
  return { id, displayName: "東京駅", formattedAddress: "東京都千代田区", location: { lat: () => 35.681236, lng: () => 139.767125 }, fetchFields }
}
const event = (value) => ({ placePrediction: { toPlace: () => value } })

test("selected place produces persistent fields and map coordinates", async () => {
  const instance = picker()
  await instance.selectPlace(event(place("tokyo")), 1)
  assert.equal(instance.placeIdTarget.value, "tokyo")
  assert.equal(instance.locationTarget.value, "東京駅 / 東京都千代田区")
  assert.equal(instance.latitudeTarget.value, 35.681236)
  assert.equal(instance.pending, false)
})

test("late response cannot overwrite a newer selection", async () => {
  const instance = picker()
  let finishFirst
  const first = instance.selectPlace(event(place("first", () => new Promise(resolve => { finishFirst = resolve }))), 1)
  await instance.selectPlace(event(place("second")), 1)
  finishFirst()
  await first
  assert.equal(instance.placeIdTarget.value, "second")
})

test("disconnected controller ignores outstanding response", async () => {
  const instance = picker()
  let finish
  const response = instance.selectPlace(event(place("tokyo", () => new Promise(resolve => { finish = resolve }))), 1)
  instance.connected = false
  instance.generation = 2
  finish()
  await response
  assert.equal(instance.placeIdTarget.value, "")
})

test("failure preserves previous selection and stops pending state", async () => {
  const instance = picker()
  instance.locationTarget.value = "大阪駅"
  await instance.selectPlace(event(place("bad", async () => { throw new Error("network") })), 1)
  assert.equal(instance.locationTarget.value, "大阪駅")
  assert.equal(instance.pending, false)
  assert.match(instance.statusTarget.textContent, /取得できませんでした/)
})

test("submission waits for a selection and allows unchanged legacy locations", () => {
  const instance = picker()
  let blocked = 0
  const submission = { preventDefault() { blocked++ } }
  instance.checkSelection(submission)
  assert.equal(blocked, 1)
  instance.locationTarget.value = "既存の手入力場所"
  instance.checkSelection(submission)
  assert.equal(blocked, 1)
  instance.pending = true
  instance.checkSelection(submission)
  assert.equal(blocked, 2)
})

test("invalid places are rejected rather than saved with missing coordinates", () => {
  assert.throws(() => placeFields({ id: "missing" }))
  assert.throws(() => placeFields({ ...place("bad"), location: { lat: () => 91, lng: () => 139 } }))
  assert.equal(placeFields({ ...place("zero"), location: { lat: () => 0, lng: () => 0 } }).latitude, 0)
})

test("API loader loads once across simultaneous requests and handles script failures", async () => {
  const scripts = []
  globalThis.window = {}
  globalThis.document = {
    createElement() { return { remove() {} } },
    head: { appendChild(script) { scripts.push(script) } }
  }
  await assert.rejects(loadGoogleMaps(""))
  const failed = loadGoogleMaps("test-key")
  scripts[0].onerror()
  await assert.rejects(failed)
  const first = loadGoogleMaps("test-key")
  const second = loadGoogleMaps("test-key")
  assert.equal(first, second)
  assert.equal(scripts.length, 2)
  assert.match(scripts[1].src, /loading=async/)
  window.google = { maps: { importLibrary() {} } }
  window.collectoryGoogleMapsReady()
  assert.equal(await first, window.google.maps)
  assert.equal(await loadGoogleMaps("test-key"), window.google.maps)
  delete globalThis.window
  delete globalThis.document
})

test("hidden exchange location does not block submission", () => {
  const instance = picker()
  instance.element = { closest: () => ({ disabled: true }) }
  instance.pending = true
  instance.checkSelection({ preventDefault() { assert.fail("Exchange must not require a location") } })
})
