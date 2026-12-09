// @ts-check

/** @typedef {{ [key: string]: unknown }} JsonObject */
/** @typedef {{ id: string, [key: string]: any }} Doc مستند Firestore بعد فك الترميز */
/** @typedef {{ token: string, project: string, exp: number }} GoogleToken */
/** @typedef {{ code?: string, name?: string, role?: string, e?: number, r?: string, n?: string, c?: string, pv?: string }} SessionPayload */
/** @typedef {{ code?: string, name?: string, role?: string, locked?: boolean, exp?: number, trialEnd?: number, subEnd?: number, prov?: string, gids?: string[], tg?: boolean, [key: string]: unknown }} UserRecord */
/** @typedef {{ k: string, max: number, seen?: boolean }} RateLimitEntry */
/** @typedef {{ v: unknown, e: number }} CacheEntry */
/** @typedef {{ id?: string, fields?: JsonObject, name?: string }} FirestoreDocument */
/** @typedef {{ env: Record<string, unknown>, req: Request, url: URL }} WorkerContext */
