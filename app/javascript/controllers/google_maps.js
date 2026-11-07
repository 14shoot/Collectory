let mapsPromise

// Keep one API load across Turbo visits and multiple map widgets.
export function loadGoogleMaps(apiKey) {
  if (window.google?.maps?.importLibrary) return Promise.resolve(window.google.maps)
  if (mapsPromise) return mapsPromise
  if (!apiKey) return Promise.reject(new Error("Maps API key is missing"))

  mapsPromise = new Promise((resolve, reject) => {
    const script = document.createElement("script")
    const callback = "collectoryGoogleMapsReady"
    const timeout = setTimeout(() => fail(), 20000)
    const cleanup = () => {
      clearTimeout(timeout)
      delete window[callback]
    }
    const fail = () => {
      cleanup()
      script.remove()
      mapsPromise = undefined
      reject(new Error("Google Maps could not be loaded"))
    }
    const previousAuthFailure = window.gm_authFailure
    window.gm_authFailure = () => {
      window.dispatchEvent(new Event("collectory:maps-error"))
      previousAuthFailure?.()
    }
    window[callback] = () => {
      cleanup()
      resolve(window.google.maps)
    }
    script.src = `https://maps.googleapis.com/maps/api/js?${new URLSearchParams({
      key: apiKey, loading: "async", callback, v: "weekly", language: "ja", region: "JP"
    })}`
    script.async = true
    script.onerror = fail
    document.head.appendChild(script)
  })
  return mapsPromise
}

export function placeFields(place) {
  const latitude = place.location?.lat()
  const longitude = place.location?.lng()
  const location = [place.displayName, place.formattedAddress].filter(Boolean).join(" / ")
  if (!place.id || !location || !Number.isFinite(latitude) || !Number.isFinite(longitude) ||
      Math.abs(latitude) > 90 || Math.abs(longitude) > 180) {
    throw new Error("Selected place has no usable location")
  }
  return { location, placeId: place.id, latitude, longitude }
}
