// Serves the lesson audio from the R2 bucket on a free workers.dev address,
// so no domain is needed. Bind the bucket to this Worker as AUDIO.
//
//   GET  /lessons/001.mp4                  whole file (downloads)
//   GET  /lessons/001.mp4 + Range header   one piece (streaming and seeking: 206)
//   HEAD /lessons/001.mp4                  size only
//
// Deploy: Cloudflare dashboard -> Workers & Pages -> Create -> "Hello World" ->
// Edit code -> paste this file -> Deploy; then Settings -> Bindings -> R2 bucket,
// variable name AUDIO.

const CORS = {
  'access-control-allow-origin': '*',
  'access-control-allow-methods': 'GET, HEAD, OPTIONS',
  'access-control-allow-headers': 'Range',
  'access-control-expose-headers': 'Content-Length, Content-Range, Accept-Ranges, ETag',
};

// R2 now and then fails a read for a moment (the "uncaught exception" 500s in the metrics):
// one more try after a short pause almost always works.
async function twice(read) {
  try {
    return await read();
  } catch {
    await new Promise((done) => setTimeout(done, 200));
    return read();
  }
}

export default {
  async fetch(request, env) {
    if (request.method === 'OPTIONS') return new Response(null, { headers: CORS });
    if (request.method !== 'GET' && request.method !== 'HEAD') {
      return new Response('Method not allowed', { status: 405, headers: CORS });
    }

    // Only plain file names under the bucket: no "..", no empty key.
    const key = decodeURIComponent(new URL(request.url).pathname.slice(1));
    if (!key || key.includes('..') || !/^[\w.\/-]+$/.test(key)) {
      return new Response('Not found', { status: 404, headers: CORS });
    }

    const wantsRange = request.headers.has('range');
    let object;
    try {
      object =
        request.method === 'HEAD'
          ? await twice(() => env.AUDIO.head(key))
          : await twice(() => env.AUDIO.get(key, { range: request.headers, onlyIf: request.headers }));
    } catch (error) {
      // R2 throws when the piece asked for lies past the end of the file.
      const file = wantsRange ? await twice(() => env.AUDIO.head(key)) : null;
      const from = Number(/^bytes=(\d+)-/.exec(request.headers.get('range') ?? '')?.[1] ?? -1);
      if (file === null || from < file.size) throw error;
      return new Response(null, { status: 416, headers: { ...CORS, 'content-range': `bytes */${file.size}` } });
    }
    if (object === null) return new Response('Not found', { status: 404, headers: CORS });

    const headers = new Headers(CORS);
    object.writeHttpMetadata(headers); // Content-Type and Cache-Control set at upload
    headers.set('etag', object.httpEtag);
    headers.set('accept-ranges', 'bytes');

    // HEAD, or an If-None-Match that matched: no body.
    if (request.method === 'HEAD') {
      headers.set('content-length', String(object.size));
      return new Response(null, { headers });
    }
    if (!('body' in object)) return new Response(null, { status: 304, headers });

    if (wantsRange && object.range) {
      const size = object.size;
      const r = object.range;
      let start;
      let end;
      if (r.suffix !== undefined) { // R2 always has the key, usually empty
        start = Math.max(0, size - r.suffix);
        end = size - 1;
      } else {
        start = r.offset ?? 0;
        end = r.length === undefined ? size - 1 : Math.min(size - 1, start + r.length - 1);
      }
      headers.set('content-range', `bytes ${start}-${end}/${size}`);
      headers.set('content-length', String(end - start + 1));
      return new Response(object.body, { status: 206, headers });
    }

    headers.set('content-length', String(object.size));
    return new Response(object.body, { headers });
  },
};
