import test from "node:test"
import assert from "node:assert/strict"
import { readFile } from "node:fs/promises"
import vm from "node:vm"

const source = await readFile(new URL("../../app/javascript/controllers/exchange_confirmation_controller.js", import.meta.url), "utf8")
const module = new vm.SourceTextModule(source)
await module.link(() => new vm.SyntheticModule(["Controller"], function () {
  this.setExport("Controller", class {})
}))
await module.evaluate()

function setup() {
  const controller = new module.namespace.default()
  controller.element = { reportValidity: () => true }
  controller.proposalTarget = { value: "郵送希望です。\n<script>test</script>", focus() {} }
  controller.previewTarget = { textContent: "" }
  controller.headingTarget = { focus() {} }
  controller.sendTarget = {}
  controller.dialogTarget = { open: false, showModal() { this.open = true }, close() { this.open = false } }
  return controller
}
function submit(controller, submitter = {}) {
  let prevented = false
  controller.review({ submitter, preventDefault() { prevented = true } })
  return prevented
}

test("first submit only previews exact text and final submit sends", () => {
  const controller = setup()
  assert.equal(submit(controller), true)
  assert.equal(controller.dialogTarget.open, true)
  assert.equal(controller.previewTarget.textContent, controller.proposalTarget.value)
  assert.equal(submit(controller, controller.sendTarget), false)
  assert.equal(controller.dialogTarget.open, false)
})

test("editing preserves input and changed content must be reviewed again", () => {
  const controller = setup()
  submit(controller)
  const original = controller.proposalTarget.value
  controller.edit()
  assert.equal(controller.proposalTarget.value, original)
  assert.equal(controller.dialogTarget.open, false)
  controller.proposalTarget.value = "手渡し希望です"
  assert.equal(submit(controller, controller.sendTarget), true)
  assert.equal(controller.previewTarget.textContent, "手渡し希望です")
  controller.proposalTarget.value = "変更"
  assert.equal(submit(controller, controller.sendTarget), true)
  assert.equal(controller.previewTarget.textContent, "変更")
})

test("invalid input cannot open preview and cached page closes dialog", () => {
  const controller = setup()
  controller.element.reportValidity = () => false
  assert.equal(submit(controller), true)
  assert.equal(controller.dialogTarget.open, false)
  controller.dialogTarget.open = true
  controller.close()
  assert.equal(controller.dialogTarget.open, false)
})
