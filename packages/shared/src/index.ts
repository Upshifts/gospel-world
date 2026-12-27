/**
 * Shared constants that mirror database enums in the Phase 1 schema.
 * Keep these in step with the migrations in supabase/migrations (from M1).
 */

/** Lifecycle of a song or album in the catalogue (Phase 1, section 4.5). */
export const CATALOGUE_STATUSES = [
  'draft',
  'submitted',
  'in_review',
  'changes_requested',
  'rejected',
  'published',
  'withdrawn',
  'taken_down',
] as const;
export type CatalogueStatus = (typeof CATALOGUE_STATUSES)[number];

/** Lifecycle of a rights licence (Phase 1, section 5.6). */
export const LICENCE_STATUSES = ['pending', 'verified', 'rejected', 'expired', 'revoked'] as const;
export type LicenceStatus = (typeof LICENCE_STATUSES)[number];

/** How permission to publish was granted (Phase 1, section 6.2). */
export const PERMISSION_SOURCES = [
  'direct_artist_licence',
  'label_agreement',
  'creative_commons',
  'public_domain',
] as const;
export type PermissionSource = (typeof PERMISSION_SOURCES)[number];

/** Platform roles. Stored only in user_roles; never trusted from the client. */
export const PLATFORM_ROLES = ['listener', 'artist', 'moderator', 'admin'] as const;
export type PlatformRole = (typeof PLATFORM_ROLES)[number];

/**
 * Interface languages shipped in V1 (client decision, Phase 1 approval, section 5).
 * Music metadata is NOT limited to these: it accepts any Unicode language tag.
 */
export const UI_LANGUAGES = ['en', 'pt'] as const;
export type UiLanguage = (typeof UI_LANGUAGES)[number];

/**
 * Initial priority markets. These are for planning and onboarding only.
 * They must never be used as an access restriction (client decision, section 4).
 */
export const PRIORITY_MARKETS = ['MZ', 'ZW', 'NG', 'ZA', 'GH'] as const;
export type PriorityMarket = (typeof PRIORITY_MARKETS)[number];

/** Maximum duration of a stream-authorisation token, in seconds (Phase 1, section 4.2). */
export const STREAM_TOKEN_TTL_SECONDS = 300;

/** Type guard for any value in a readonly tuple of string literals. */
export function isOneOf<const T extends readonly string[]>(
  values: T,
  candidate: unknown,
): candidate is T[number] {
  return typeof candidate === 'string' && (values as readonly string[]).includes(candidate);
}
