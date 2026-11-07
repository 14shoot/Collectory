import { Controller } from "@hotwired/stimulus"
import { loadGoogleMaps, placeFields } from "controllers/google_maps"

export default class extends Controller {
  static targets = ["search", "map", "status", "selection", "location", "placeId", "latitude", "longitude"]
  static values = { apiKey: String, editable: Boolean }

  async connect() {
    this.connected = true
    this.generation = (this.generation || 0) + 1
    const generation = this.generation
    this.requestNumber = 0
    this.pending = false
    this.form = this.element.closest("form")
    this.submitListener = (event) => this.checkSelection(event)
    this.form?.addEventListener("submit", this.submitListener)
    this.authFailureListener = () => this.setStatus("現在、地図サービスを利用できません。時間をおいてもう一度お試しください。", true)
    window.addEventListener("collectory:maps-error", this.authFailureListener)
    this.cacheListener = () => this.disconnect()
    document.addEventListener("turbo:before-cache", this.cacheListener)

    if (!this.apiKeyValue) {
      this.setStatus("現在、場所の検索を利用できません。時間をおいてもう一度お試しください。", true)
      return
    }
    try {
      const maps = await loadGoogleMaps(this.apiKeyValue)
      const { Map, Circle } = await maps.importLibrary("maps")
      if (!this.connected || generation !== this.generation) return
      this.maps = maps
      this.map = new Map(this.mapTarget, {
        center: { lat: 35.681236, lng: 139.767125 }, zoom: 12,
        mapTypeControl: false, streetViewControl: false, gestureHandling: "cooperative"
      })
      this.marker = new Circle({ map: this.map, radius: 25, strokeColor: "#198754", fillColor: "#198754", fillOpacity: 0.7 })
      this.showSavedPosition()

      if (this.editableValue) {
        const { PlaceAutocompleteElement } = await maps.importLibrary("places")
        if (!this.connected || generation !== this.generation) return
        this.autocomplete = new PlaceAutocompleteElement({ includedRegionCodes: ["jp"] })
        this.autocomplete.placeholder = "店舗名・駅名・住所を検索"
        this.autocomplete.setAttribute("aria-label", "場所を検索して候補から選択")
        this.autocomplete.addEventListener("gmp-select", (event) => this.selectPlace(event, generation))
        this.autocomplete.addEventListener("gmp-error", () => this.setStatus("場所を検索できませんでした。時間をおいて再度お試しください。", true))
        this.searchTarget.replaceChildren(this.autocomplete)
        this.setStatus("検索候補から場所を選んでください。保存される場所は下の「選択中の場所」です。")
      } else {
        this.setStatus("")
      }
    } catch {
      if (this.connected && generation === this.generation) {
        this.setStatus("地図を読み込めませんでした。通信状況を確認してページを再読み込みしてください。", true)
      }
    }
  }

  async selectPlace({ placePrediction }, generation) {
    const requestNumber = ++this.requestNumber
    this.pending = true
    this.setStatus("場所を確認しています…")
    try {
      const place = placePrediction.toPlace()
      await place.fetchFields({ fields: ["id", "displayName", "formattedAddress", "location"] })
      if (!this.connected || generation !== this.generation || requestNumber !== this.requestNumber) return
      const fields = placeFields(place)
      this.locationTarget.value = fields.location
      this.placeIdTarget.value = fields.placeId
      this.latitudeTarget.value = fields.latitude
      this.longitudeTarget.value = fields.longitude
      this.selectionTarget.textContent = fields.location
      this.showSavedPosition()
      this.setStatus("場所を選択しました。地図で位置を確認してください。")
    } catch {
      if (this.connected && generation === this.generation && requestNumber === this.requestNumber) {
        this.setStatus("この場所を取得できませんでした。別の候補を選んでください。選択中の場所は変更されていません。", true)
      }
    } finally {
      if (generation === this.generation && requestNumber === this.requestNumber) this.pending = false
    }
  }

  showSavedPosition() {
    if (!this.latitudeTarget.value || !this.longitudeTarget.value) return
    const center = { lat: Number(this.latitudeTarget.value), lng: Number(this.longitudeTarget.value) }
    if (!Number.isFinite(center.lat) || !Number.isFinite(center.lng)) return
    this.map.setCenter(center)
    this.map.setZoom(16)
    this.marker.setCenter(center)
  }

  checkSelection(event) {
    if (this.element.closest("fieldset")?.disabled) return
    // Legacy posts keep their existing text location until a replacement is selected.
    if (!this.pending && this.locationTarget.value) return
    event.preventDefault()
    this.setStatus(this.pending ? "場所の取得が終わってから投稿してください。" : "検索候補から場所を選択してください。", true)
    this.statusTarget.focus()
  }

  setStatus(message, error = false) {
    this.statusTarget.textContent = message
    this.statusTarget.classList.toggle("text-danger", error)
  }

  disconnect() {
    this.connected = false
    this.generation += 1
    this.form?.removeEventListener("submit", this.submitListener)
    window.removeEventListener("collectory:maps-error", this.authFailureListener)
    document.removeEventListener("turbo:before-cache", this.cacheListener)
    this.marker?.setMap(null)
    if (this.map && this.maps) this.maps.event.clearInstanceListeners(this.map)
    if (this.hasSearchTarget) this.searchTarget.replaceChildren()
    this.mapTarget.replaceChildren()
    this.marker = null
    this.map = null
  }
}
