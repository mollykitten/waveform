// Sends http and www to https://wavefor.mx, then serves the static page.
export default {
  fetch(request, env) {
    const url = new URL(request.url);
    const www = url.hostname === 'www.wavefor.mx';
    if (www || url.protocol === 'http:') {
      url.protocol = 'https:';
      if (www) url.hostname = 'wavefor.mx';
      return Response.redirect(url.toString(), 301);
    }
    return env.ASSETS.fetch(request);
  },
};
