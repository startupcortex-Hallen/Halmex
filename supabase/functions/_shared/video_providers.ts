// Arquitetura desacoplada de provedores de vídeo.
// O Flutter nunca recebe credenciais; a Edge Function negocia upload,
// playback temporário, status, thumbnail e exclusão.
//
// Provedores operacionais nesta versão:
// - kinescope: free plan (100 min de armazenamento / 200 GB de tráfego)
// - bunny: Stream com URLs HLS assinadas
// - external: URL direta para seeds/homologação
//
// Mux e Panda ficam mapeados para evolução futura.

export type VideoProviderName = 'kinescope' | 'bunny' | 'mux' | 'panda' | 'external';
export type VideoStatus = 'pending' | 'uploading' | 'processing' | 'ready' | 'failed' | 'deleted';

export interface UploadTicket {
  provider: VideoProviderName;
  providerVideoId: string;
  uploadUrl?: string;
  uploadMethod?: string;
  uploadHeaders?: Record<string, string>;
  uploadProtocol?: 'binary' | 'tus' | 'none';
  expiresAt?: string;
  metadata?: Record<string, unknown>;
}

export interface VideoInfo {
  status: VideoStatus;
  durationSeconds: number;
  thumbnailUrl?: string | null;
  hlsUrl?: string | null;
  mp4Url?: string | null;
  embedUrl?: string | null;
  error?: string | null;
  metadata?: Record<string, unknown>;
}

export interface PlaybackInfo extends VideoInfo {
  provider: VideoProviderName;
  expiresAt?: string | null;
}

export interface CreateUploadInput {
  title: string;
  filename: string;
  filesize?: number;
  fileType?: string;
}

export interface VideoProvider {
  name: VideoProviderName;
  createUpload(input: CreateUploadInput): Promise<UploadTicket>;
  getVideo(providerVideoId: string): Promise<VideoInfo>;
  getPlayback(providerVideoId: string, options?: {
    ttlSeconds?: number;
    userId?: string;
    metadata?: Record<string, unknown>;
  }): Promise<PlaybackInfo>;
  deleteVideo(providerVideoId: string): Promise<void>;
}

export class VideoProviderError extends Error {
  constructor(message: string, readonly code = 'video_provider_error') {
    super(message);
  }
}

export function providerFromEnv(): VideoProviderName {
  const raw = (Deno.env.get('VIDEO_PROVIDER') ?? 'kinescope').toLowerCase();
  const allowed: VideoProviderName[] = ['kinescope', 'bunny', 'mux', 'panda', 'external'];
  return allowed.includes(raw as VideoProviderName) ? (raw as VideoProviderName) : 'kinescope';
}

export function createVideoProvider(name: VideoProviderName = providerFromEnv()): VideoProvider {
  switch (name) {
    case 'kinescope':
      return new KinescopeProvider();
    case 'bunny':
      return new BunnyProvider();
    case 'external':
      return new ExternalProvider();
    case 'mux':
    case 'panda':
      throw new VideoProviderError(
        `Provedor ${name} mapeado na arquitetura, mas não habilitado nesta versão.`,
        'provider_not_enabled',
      );
    default:
      throw new VideoProviderError('Provedor de vídeo desconhecido.', 'provider_not_found');
  }
}

function env(name: string): string {
  const value = (Deno.env.get(name) ?? '').trim();
  if (!value) throw new VideoProviderError(`Configure o secret ${name}.`, 'provider_not_configured');
  return value;
}

function optionalEnv(name: string): string {
  return (Deno.env.get(name) ?? '').trim();
}

async function sha256Hex(value: string): Promise<string> {
  const bytes = new TextEncoder().encode(value);
  const digest = await crypto.subtle.digest('SHA-256', bytes);
  return Array.from(new Uint8Array(digest))
    .map((byte) => byte.toString(16).padStart(2, '0'))
    .join('');
}

function base64Url(input: Uint8Array | string): string {
  const bytes = typeof input === 'string' ? new TextEncoder().encode(input) : input;
  let binary = '';
  bytes.forEach((byte) => {
    binary += String.fromCharCode(byte);
  });
  return btoa(binary).replace(/\+/g, '-').replace(/\//g, '_').replace(/=+$/g, '');
}

async function signJwt(payload: Record<string, unknown>, secret: string): Promise<string> {
  const header = base64Url(JSON.stringify({ alg: 'HS256', typ: 'JWT' }));
  const body = base64Url(JSON.stringify(payload));
  const data = `${header}.${body}`;
  const key = await crypto.subtle.importKey(
    'raw',
    new TextEncoder().encode(secret),
    { name: 'HMAC', hash: 'SHA-256' },
    false,
    ['sign'],
  );
  const signature = await crypto.subtle.sign('HMAC', key, new TextEncoder().encode(data));
  return `${data}.${base64Url(new Uint8Array(signature))}`;
}

// ---------------------------------------------------------------------------
// Kinescope
// ---------------------------------------------------------------------------

class KinescopeProvider implements VideoProvider {
  name: VideoProviderName = 'kinescope';

  private get token(): string {
    return env('KINESCOPE_API_TOKEN');
  }

  private get projectId(): string {
    return env('KINESCOPE_PROJECT_ID');
  }

  private async request(path: string, init: RequestInit = {}): Promise<any> {
    const response = await fetch(`https://api.kinescope.io/v1${path}`, {
      ...init,
      headers: {
        Authorization: `Bearer ${this.token}`,
        'Content-Type': 'application/json',
        ...(init.headers ?? {}),
      },
    });
    const body = await response.json().catch(() => ({}));
    if (!response.ok) {
      throw new VideoProviderError(
        body?.error?.message ?? `Kinescope retornou HTTP ${response.status}.`,
        'kinescope_error',
      );
    }
    return body;
  }

  async createUpload(input: CreateUploadInput): Promise<UploadTicket> {
    const response = await fetch('https://uploader.kinescope.io/v2/init', {
      method: 'POST',
      headers: {
        Authorization: `Bearer ${this.token}`,
        'Content-Type': 'application/json',
      },
      body: JSON.stringify({
        type: 'video',
        parent_id: this.projectId,
        title: input.title || input.filename || 'Aula',
        filename: input.filename || 'aula.mp4',
        filesize: input.filesize && input.filesize > 0 ? input.filesize : undefined,
      }),
    });
    const body = await response.json().catch(() => ({}));
    if (!response.ok || !body?.data?.id || !body?.data?.endpoint) {
      throw new VideoProviderError(
        body?.error?.message ?? `Kinescope não criou a sessão de upload (HTTP ${response.status}).`,
        'kinescope_upload_error',
      );
    }
    return {
      provider: this.name,
      providerVideoId: String(body.data.id),
      uploadUrl: String(body.data.endpoint),
      uploadMethod: 'POST',
      uploadHeaders: {
        'Content-Type': input.fileType || 'application/octet-stream',
      },
      uploadProtocol: 'binary',
      expiresAt: new Date(Date.now() + 60 * 60 * 1000).toISOString(),
      metadata: { kinescopeProjectId: this.projectId },
    };
  }

  async getVideo(providerVideoId: string): Promise<VideoInfo> {
    const response = await this.request(`/videos/${encodeURIComponent(providerVideoId)}`);
    const video = response?.data ?? {};
    const rawStatus = String(video.status ?? 'pending');
    const status: VideoStatus =
      rawStatus === 'done'
        ? 'ready'
        : rawStatus === 'error' || rawStatus === 'aborted'
          ? 'failed'
          : rawStatus === 'uploading'
            ? 'uploading'
            : 'processing';

    const poster = video.poster?.md ?? video.poster?.original ?? video.poster?.sm ?? null;
    const assets = Array.isArray(video.assets) ? video.assets : [];
    const mp4 = assets.find((asset: any) => asset?.url && String(asset?.quality ?? '').includes('720'))
      ?? assets.find((asset: any) => asset?.url)
      ?? null;

    return {
      status,
      durationSeconds: Math.round(Number(video.duration ?? 0)),
      thumbnailUrl: poster,
      hlsUrl: video.hls_link ?? null,
      mp4Url: mp4?.url ?? null,
      embedUrl: video.embed_link ?? video.play_link ?? null,
      error: rawStatus === 'error' ? String(video.progress ?? 'Falha no processamento') : null,
      metadata: {
        providerStatus: rawStatus,
        progress: video.progress ?? null,
        kinescopeVideoId: video.id ?? providerVideoId,
      },
    };
  }

  async getPlayback(providerVideoId: string, options?: {
    ttlSeconds?: number;
    userId?: string;
    metadata?: Record<string, unknown>;
  }): Promise<PlaybackInfo> {
    const info = await this.getVideo(providerVideoId);
    const ttl = Math.max(Number(options?.ttlSeconds ?? 3600), 60);
    const expiresAt = new Date(Date.now() + ttl * 1000).toISOString();
    const authSecret = optionalEnv('KINESCOPE_AUTH_SECRET');
    let embedUrl = info.embedUrl ?? null;

    if (embedUrl && authSecret && options?.userId) {
      const token = await signJwt(
        {
          sub: options.userId,
          aud: 'kinescope',
          iss: 'halmex-academy',
          iat: Math.floor(Date.now() / 1000),
          exp: Math.floor(Date.now() / 1000) + ttl,
        },
        authSecret,
      );
      const separator = embedUrl.includes('?') ? '&' : '?';
      embedUrl = `${embedUrl}${separator}drmauthtoken=${encodeURIComponent(token)}`;
    }

    return {
      ...info,
      provider: this.name,
      embedUrl,
      expiresAt,
    };
  }

  async deleteVideo(providerVideoId: string): Promise<void> {
    await this.request(`/videos/${encodeURIComponent(providerVideoId)}`, { method: 'DELETE' });
  }
}

// ---------------------------------------------------------------------------
// Bunny Stream
// ---------------------------------------------------------------------------

class BunnyProvider implements VideoProvider {
  name: VideoProviderName = 'bunny';

  private get libraryId(): string {
    return env('BUNNY_STREAM_LIBRARY_ID');
  }

  private get apiKey(): string {
    return env('BUNNY_STREAM_API_KEY');
  }

  private get pullZone(): string {
    return env('BUNNY_STREAM_PULL_ZONE').replace(/\/+$/, '');
  }

  private get tokenKey(): string {
    return optionalEnv('BUNNY_STREAM_TOKEN_KEY');
  }

  private async request(path: string, init: RequestInit = {}): Promise<any> {
    const response = await fetch(`https://video.bunnycdn.com/library/${this.libraryId}${path}`, {
      ...init,
      headers: {
        AccessKey: this.apiKey,
        Accept: 'application/json',
        'Content-Type': 'application/json',
        ...(init.headers ?? {}),
      },
    });
    const text = await response.text();
    const body = text ? JSON.parse(text) : {};
    if (!response.ok) {
      throw new VideoProviderError(
        body?.message ?? `Bunny Stream retornou HTTP ${response.status}.`,
        'bunny_error',
      );
    }
    return body;
  }

  private async signedUrl(path: string, ttlSeconds: number): Promise<{ url: string; expiresAt: string }> {
    const expires = Math.floor(Date.now() / 1000) + Math.max(ttlSeconds, 60);
    const base = `${this.pullZone}${path}`;
    if (!this.tokenKey) {
      return { url: base, expiresAt: new Date(expires * 1000).toISOString() };
    }
    const token = await sha256Hex(`${this.tokenKey}${path}${expires}`);
    return {
      url: `${base}?token=${token}&expires=${expires}`,
      expiresAt: new Date(expires * 1000).toISOString(),
    };
  }

  async createUpload(input: CreateUploadInput): Promise<UploadTicket> {
    const video = await this.request('/videos', {
      method: 'POST',
      body: JSON.stringify({ title: input.title || input.filename || 'Aula' }),
    });
    const guid = String(video?.guid ?? '');
    if (!guid) throw new VideoProviderError('Bunny não retornou o ID do vídeo.', 'bunny_upload_error');

    const expires = Math.floor(Date.now() / 1000) + 3600;
    const signature = await sha256Hex(`${this.libraryId}${this.apiKey}${expires}${guid}`);

    return {
      provider: this.name,
      providerVideoId: guid,
      uploadUrl: 'https://video.bunnycdn.com/tusupload',
      uploadMethod: 'PATCH',
      uploadHeaders: {
        AuthorizationSignature: signature,
        AuthorizationExpire: String(expires),
        VideoId: guid,
        LibraryId: this.libraryId,
        'Tus-Resumable': '1.0.0',
        'Content-Type': 'application/offset+octet-stream',
      },
      uploadProtocol: 'tus',
      expiresAt: new Date(expires * 1000).toISOString(),
      metadata: { bunnyLibraryId: this.libraryId },
    };
  }

  async getVideo(providerVideoId: string): Promise<VideoInfo> {
    const video = await this.request(`/videos/${encodeURIComponent(providerVideoId)}`);
    const rawStatus = Number(video?.status ?? 0);
    const status: VideoStatus =
      rawStatus === 4 ? 'ready' : rawStatus === 5 ? 'failed' : rawStatus === 0 ? 'pending' : 'processing';
    const thumbnail = `${this.pullZone}/${providerVideoId}/thumbnail.jpg`;
    return {
      status,
      durationSeconds: Math.round(Number(video?.length ?? video?.duration ?? 0)),
      thumbnailUrl: thumbnail,
      hlsUrl: `${this.pullZone}/${providerVideoId}/playlist.m3u8`,
      mp4Url: `${this.pullZone}/${providerVideoId}/play_720p.mp4`,
      embedUrl: null,
      error: rawStatus === 5 ? String(video?.encodeProgress ?? 'Falha no processamento') : null,
      metadata: {
        providerStatus: rawStatus,
        encodeProgress: video?.encodeProgress ?? null,
        bunnyVideoId: providerVideoId,
      },
    };
  }

  async getPlayback(providerVideoId: string, options?: {
    ttlSeconds?: number;
    userId?: string;
    metadata?: Record<string, unknown>;
  }): Promise<PlaybackInfo> {
    const info = await this.getVideo(providerVideoId);
    const ttl = Math.max(Number(options?.ttlSeconds ?? 3600), 60);
    const hls = await this.signedUrl(`/${providerVideoId}/playlist.m3u8`, ttl);
    const mp4 = await this.signedUrl(`/${providerVideoId}/play_720p.mp4`, ttl);
    return {
      ...info,
      provider: this.name,
      hlsUrl: hls.url,
      mp4Url: mp4.url,
      expiresAt: hls.expiresAt,
    };
  }

  async deleteVideo(providerVideoId: string): Promise<void> {
    await this.request(`/videos/${encodeURIComponent(providerVideoId)}`, { method: 'DELETE' });
  }
}

// ---------------------------------------------------------------------------
// External (seeds/homologação)
// ---------------------------------------------------------------------------

class ExternalProvider implements VideoProvider {
  name: VideoProviderName = 'external';

  async createUpload(input: CreateUploadInput): Promise<UploadTicket> {
    return {
      provider: this.name,
      providerVideoId: `external-${Date.now()}`,
      uploadProtocol: 'none',
      metadata: { title: input.title },
    };
  }

  async getVideo(providerVideoId: string): Promise<VideoInfo> {
    return {
      status: 'ready',
      durationSeconds: 0,
      metadata: { providerVideoId },
    };
  }

  async getPlayback(providerVideoId: string, options?: {
    ttlSeconds?: number;
    userId?: string;
    metadata?: Record<string, unknown>;
  }): Promise<PlaybackInfo> {
    const metadata = options?.metadata ?? {};
    const hls = typeof metadata.playback_url === 'string' ? metadata.playback_url : null;
    const mp4 = typeof metadata.mp4_url === 'string'
      ? metadata.mp4_url
      : typeof metadata.playback_url === 'string'
        ? metadata.playback_url
        : null;
    return {
      provider: this.name,
      status: 'ready',
      durationSeconds: Math.round(Number(metadata.duration_seconds ?? 0)),
      thumbnailUrl: typeof metadata.thumbnail_url === 'string' ? metadata.thumbnail_url : null,
      hlsUrl: hls,
      mp4Url: mp4,
      embedUrl: typeof metadata.embed_url === 'string' ? metadata.embed_url : null,
      expiresAt: new Date(Date.now() + 3600 * 1000).toISOString(),
    };
  }

  async deleteVideo(_providerVideoId: string): Promise<void> {
    // Nada a excluir fora do banco.
  }
}
