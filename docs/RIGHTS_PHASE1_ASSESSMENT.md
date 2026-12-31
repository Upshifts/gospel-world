# Barak rights, licensing and royalties
## Phase 1: assessment of the existing app, and architecture proposal
30 December 2026. This follows the "Global Music Rights, Licensing & Royalty Management" brief.

## 1. What exists today

| Area | State | Decision |
|---|---|---|
| Listener app | Web app served by a Cloudflare Worker, shown inside a native Android app that also plays the phone's own songs | Keep |
| Database | Supabase Postgres, 31 tables, row-level security on all of them | Extend |
| Sign-in | Supabase Auth. Roles: listener, artist, moderator, admin. Listening needs no account | Keep |
| Audio | Private Backblaze B2 bucket. The Worker issues 5-minute links after a rights check | Keep |
| Uploads | Artist upload to a private quarantine bucket, then a transcoder | Keep; review queue screens come in Phase 4 |
| Audit log | `admin_audit_log`, append-only | Reuse as `audit_logs` |
| Takedowns | `copyright_reports`, `takedown_actions` (no screens) | Reuse as takedown requests |
| Listening counts | `stream_events` table exists, nothing writes to it | Phase 6 |
| Downloads | `downloads` table exists, no download feature | Phase 5 |
| Royalties, donations, fund | Nothing | Phases 6 and 7 |

## 2. Problems found

1. **One licence per song.** The recording and the composition were not separate, so a song could be published with only half the permission it needs. *Fixed in Phases 2 and 3.*
2. **The country came from the app.** `/play?country=` trusted whatever was sent. *Fixed: Cloudflare measures it.*
3. **The catalogue ignored territory.** Songs were listed where they could not play. *Fixed.*
4. **A licence could be marked verified with no proof attached.** *Fixed: the database refuses.*
5. **`admin_publish_song` could never succeed** because it did not set the publication time. *Fixed.*
6. **Nothing ran the daily expiry sweep.** *Fixed: scheduled 00:10 UTC. The engine also checks dates at the moment of play.*
7. **No listening events are recorded.** Royalties cannot be calculated until this is built and protected from abuse (Phase 6).

## 3. Architecture

- **Two assets.** `recordings` (master and performers) and `compositions` (words and music). `songs` stays as the track a listener sees, and points to one recording. A medley has several compositions.
- **Owners.** `rights_holders`, `ownership_splits` (claimed, verified, rejected), `contributors`.
- **Permission.** `licence_agreements` (who, when, terms), `licence_territories` (where), `track_rights` (which asset, which uses).
- **Proof.** `rights_evidence`, private and permanent.
- **One decision.** `evaluate_track(song, country, purpose, time)` returns APPROVED, PENDING_VERIFICATION, RESTRICTED_BY_TERRITORY, EXPIRED, DISPUTED or REJECTED, with the reason for each right. Publishing, the catalogue and playback all call it.

### Names in the brief and where they live
| Brief | Table |
|---|---|
| tracks | `songs` |
| audit_logs | `admin_audit_log` |
| takedown_requests | `copyright_reports` with `takedown_actions` |
| all other rights names | same name |
| royalty_*, donations, grants, sponsorships, music_rights_fund | Phases 6 and 7 |

## 4. Legal dependencies that code cannot settle
- A legal entity to sign agreements (`PROJECT_OWNER_NAME=TBD-legal-entity`).
- A lawyer's review of the agreement templates, the takedown procedure and the public-domain reasoning.
- For any song still in copyright: licences from the collecting societies or publishers in each country. Nonprofit status does not remove this.
- Tax and withholding rules before any royalty is paid (Phase 6).
- Rules for receiving donations in each country (Phase 7).

---

# Phase 2: rights registry
**Files:** `supabase/migrations/0011_rights_registry.sql`, `supabase/tests/licence_engine.sql`.
**Security:** only rights admins can write. An artist can read the recording, ownership and permission rows of their own songs. Agreements, money terms and evidence are for rights admins only. Anonymous users can read none of it. Every change is in the audit log.
**Accepted when:** nothing can be verified without evidence; verified ownership can never pass 100% in any country; every agreement states its own financial model; the person who decides is the person recorded.

# Phase 3: licence engine and territories
**Files:** `0012_licence_engine.sql`, `0013_catalogue_unknown_country.sql`, `services/playback-worker/src/index.ts`, `services/listener-web/app.js`.
**Security:** the listener's country is measured by Cloudflare. A VPN can still make a listener appear elsewhere; this is the usual industry limit. Titles of published songs are readable through the public API from any country; the audio is not.
**Changed behaviour:** `music_licences` now governs artwork and lyrics only. `admin_add_licence` was removed because it bypassed the separate-asset rule. No licences existed, so nothing was migrated.
**Tests:** licence engine 42, rights and access 48, audio pipeline 11, all passing on a clean database built from the migrations.
**Accepted when:** a song plays only where every required right is approved; it stops the day after a licence ends; an open dispute pauses it everywhere; a permission to stream is never treated as a permission to download.

## Public-domain songs
Recordings and compositions are checked separately and limited to MZ, ZW, ZA, NG, GB and US, the countries that were checked. Ghana and all others stay closed until checked. The check was made by Claude at the owner's request. It is research, not legal advice, and a lawyer has not reviewed it.

**Published 30 December 2026 (112 songs):** Spirituals 29, Old Hymns: America 54, Old Hymns: Britain 29. Sources: Library of Congress National Jukebox and the Internet Archive.
**Not published:**
- Nigeria: Rev. J. J. Ransome-Kuti's 1922 Yoruba hymns are old enough, but no openly available copy of the audio was found.
- South Africa: Sol Plaatje's 1923 "Nkosi Sikelel' iAfrika" is marked public domain on Wikimedia Commons; the download was refused by the site's rate limit.
- Mozambique and Zimbabwe: no recording found that is clearly free. Later archive recordings (Hugh Tracey / ILAM) are not cleared.
- British hymns whose tune could not be identified from the record.

---

# Phase 4: artist and label portals
**Files:** `services/studio-web/`, `supabase/functions/portal/`, `supabase/migrations/0015_portals.sql`, `supabase/tests/portal.sql`, plus a link in the listener app and an Android change that opens outside links in the browser.
**How people join:** they ask at `/studio`; a rights admin approves and sends a one-time private link. No email service is needed.
**Security:** invitation codes are stored only as hashes and expire in 7 days; uploads go to private storage and the real file type is checked on the server; an artist sees only their own songs and a label only the artists it manages; nobody can approve their own song without the admin role; a new artist's name stays hidden until their first song is approved; a report never blocks a song until an admin decides.
**Tests:** portal and review rules 43, licence engine 42, rights and access 48, audio 11, all passing on a clean database; the whole journey from request to approval and withdrawal walked through in a browser against that database.
The same journey was then run on the live service with a marked test artist, whose test song was withdrawn.
**Not in this phase:** plays, statements and payments (Phase 6), offline downloads (Phase 5), the formal claims procedure (Phase 8), cover pictures.
**Legal dependencies:** a lawyer should review the declaration text (version 2026-12) and write the agreement that labels and royalty artists must sign.
**Accepted when:** no song is published without a signed declaration, the papers its answers require, and four checks confirmed by a named admin.

## Phase 5: offline listening

**What it does.** In the Android app a listener with a free account can keep a published song on the phone and play it without internet. Listening online still needs no account.

| Rule in the specification | How it is met |
|---|---|
| Encrypted, app-managed files, no MP3 export | Each song is encrypted (AES-128, counter mode) with its own random key in the app's private storage. The keys, the account and unsent plays are in one file sealed (AES-256-GCM) by a key held in Android's key store. Android backup does not carry the key, so a copied file is useless elsewhere. |
| Explicit offline permission | `evaluate_track(song, country, 'offline')` must be APPROVED: master, performer and composition rights all verified with offline permission. The button is only shown where that holds. |
| Expiry, phone limit, check-in | Defaults in `offline_settings` (30 days, 2 phones per song, check-in every 7 days, 3 phones per account, 500 songs per phone). Any limit in `offline_download_permissions` replaces the default, the strictest of a song's permissions wins, and no licence outlives its agreement. |
| Periodic validation, remote revocation | The phone checks in when opened, when internet returns and after songs. Expired, withdrawn or rejected songs are deleted from the phone; disputed songs and songs outside their territory are paused. A phone that never connects stops playing them at the check-in limit. |
| Account verification | A password account, plus a random secret per phone (only its hash is stored). **The email address itself is not verified**, because no email service is connected; accounts are marked `email_checked: false`. |
| Territory | The country is taken from the network by Barak's server and signed for the offline service. Requests that go around that server have no country and are refused. |
| Event queue and synchronisation | Real playing time is recorded on the phone and sent at the next connection, each with its own id so it is stored once. |
| Keeping is not a play | Keeping writes only a `downloads` row. A play is an `offline_plays` row, valid only if a licence covered it, it lasted 30 seconds, is no longer than the song, does not overlap another play and is not in the future. Others are kept with the reason they do not count. |
| Separate fees | `downloads.fee_applies` marks downloads whose agreement asks for a separate fee. No amount is assumed. |

**Files.** `supabase/migrations/0016_offline.sql`, `supabase/tests/offline.sql`, `supabase/functions/offline/`, `services/playback-worker/src/index.ts` (`/offline`), `services/listener-web/` (offline screens), `services/studio-web/studio.js` (help a listener), `android/.../Offline.kt`, `PlayerService.kt`, `MainActivity.kt`, `android/try_on_phone.py`.

**Security notes.** Password tries and sign-ups are limited per address and per email, storing only hashes. Using a password or invitation link signs out every phone and session of that account, so nobody can wait inside an account opened with an artist's email. Limits of the design: a rooted phone, or someone recording the speaker, can still copy a song; a VPN can change the country.

**Acceptance.** 29 database checks for this phase (173 in all); the live service tried with throwaway accounts, faked countries, a forged signature and a removed phone; emulator tests keep a song, play it without internet, confirm the file is not an MP3, and delete the account.

**Outstanding.** The 30-second threshold and the default limits are working values, to be replaced by what each agreement says. A privacy notice reviewed by a lawyer is needed before a public launch, because listener accounts hold names and emails. Offline plays are not yet used in any royalty calculation (Phase 6).

## Phase 6: counted plays, royalties, statements

**Counting comes first.** Online plays were not counted before this phase. Now every song link carries a ticket signed by Barak's server, naming the song, the country and the start time. A finished play is reported with its ticket. It counts once, and only if at least 30 seconds were heard, the time really passed, it is no longer than the song, and the same phone has not repeated it more than 20 times that day. Other plays are kept with the reason. No address or account is stored, only a code that changes every day. Offline plays keep their Phase 5 rules.

**From plays to money**

| Rule in the specification | How it is met |
|---|---|
| Every contract has its own model; no universal rate | `royalty_terms`, entered from the signed agreement with a note of where it says so, versioned by month. No default figure exists anywhere. A month cannot be closed while a paying agreement has no terms. |
| Pool formula | fund × (track's plays ÷ all plays in the fund) × agreed percentage, separately for recording, performance and song writing |
| Yearly fees, guarantees, income shares, per-play and society fees, offline copy fees | Yearly amounts in twelfths from the agreement's own day; guarantees topped up once, when the contract year ends, and only if funding is named; income shares from a recorded figure and source |
| Do not promise more than is funded | A fund exists only as an amount with its source. Amounts are cut, never rounded up, so lines cannot exceed it. |
| Do not pay the same entitlement twice | Unique records per month and right; a month closes once; each play is marked with the month that used it; promising more than 100% of a right blocks the month; a payment reference can be used once per person |
| Currency, tax, minimums, carry-forward | Rate with date and source (within 45 days of month end); withholding needs a stated rule; unpaid balances carry into the next statement |
| Corrections and audit | Closed months, statements, lines and payments cannot be edited or deleted, even by the server. Mistakes are fixed by a visible correction or reversal. Every action is in the audit log with the person's name. |
| Disputes | Money for a disputed song is held until the claim is settled |
| Artists see only their own | `portal_royalties()` and `royalty_statement()` check the owner; tables are readable by rights admins only |

A month can be closed from the 8th of the next month, so phones that were offline can report. A play that arrives later counts in the next open month.

**Files.** `supabase/migrations/0017_royalties.sql`, `supabase/tests/royalties.sql`, `supabase/functions/heard/`, `services/playback-worker/src/index.ts` (`/play` tickets, `/heard`), `services/listener-web/app.js`, `services/studio-web/` (Plays and royalties, statements), `android/.../Heard.kt`, `PlayerService.kt`, `Offline.kt`.

**Security notes.** Barak never moves money and never stores bank details: payments are recorded after they are made elsewhere. Someone patient enough can still leave songs playing to raise a count; the daily limits reduce it and unusual counts should be looked at before closing a month. Plays from app versions before 2.6.0 are not counted.

**Acceptance.** 39 database checks against figures worked out by hand (212 in all), a whole quarter walked through in a browser as owner and as artist, and the live service tried with changed, reused, hurried and forged tickets.

**Outstanding.** No paying agreement exists yet, so nothing is owed. The legal entity, the agreement template, tax withholding rules for each country and society tariffs all need professional advice before the first payment. `revenue_share` needs a written definition of the income it is taken from.

## Phase 7: donations and the Music Rights Fund

**Three pots in each currency.** General money, money given for a named purpose, and the Music Rights Fund. Royalties can only be promised from the Fund.

| Rule in the specification | How it is met |
|---|---|
| Donations, church gifts, sponsorships, grants | `donations` holds every amount received, by kind of giver. Grants and sponsorships are written promises in `funding_agreements` (kind `grant` or `sponsorship`) and count only when money arrives. |
| Restricted is never treated as unrestricted | The giver's condition is fixed when recorded, and a written agreement's condition overrides what is typed. A gift with a purpose can only be spent by naming that gift, up to what is left of it. A gift for artists goes to the Fund and can never move to general money. |
| Yearly budget for the Fund | `fund_budgets`: the most general money that may move to the Fund in a year. No budget, no move. |
| No promises beyond the money | A month's fund cannot be set above what is free, and a month cannot be closed if everything it adds is more than the Fund holds. A positive correction is checked too. |
| Minimum guarantees funded and recorded | The guaranteed amount must be put aside in the Fund before any month of that agreement can be closed. It is then used only for that agreement. |
| Running costs apart from rights liabilities | `operating_expenses` cannot touch the Fund. Unpaid and paid royalties are shown separately. |
| Auditable | Gifts, spending and moves cannot be edited or deleted. A bounced gift or failed payment gets an opposite record with the reason. Gift numbers have no gaps. Every action is in the audit log. |

An earned royalty is taken from the Fund when its month closes, not when it is paid, so money already owed cannot be promised twice.

**Files.** `supabase/migrations/0018_music_rights_fund.sql`, `supabase/tests/funds.sql`, `services/studio-web/studio.js`.

**Security notes.** Only rights admins can read or write any of this. Donor names are kept only if given; no emails, phone numbers or card or bank details are stored.

**Acceptance.** 27 database checks (239 in all), including attempts to overspend, to use a restricted gift for something else, to record a gift twice, and to promise more than the Fund holds; the pages walked through in a browser in both languages.

**Outstanding.** Barak does not collect donations: that needs a registered organisation, a bank or payment account in its name, and rules on fundraising in each country. A donation number here is a bookkeeping number, not a tax receipt. If royalties are earned in one currency and paid in another, the difference in exchange rate on the payment day is not yet recorded as a gain or loss; an accountant should say how it should be.

## Phase 8: copyright cases, history and reports

**Cases.** Anyone can report a song at `/studio#/report`, without an account. Every complaint gets a number, a private link to follow it, and a record that nobody can edit.

| Rule in the specification | How it is met |
|---|---|
| Disputes, unauthorised uploads, samples, ended licences, expired rights, takedown requests | One kind each in `copyright_claims`. Agreements can be ended early on the Agreements page; songs nothing else covers stop at once. Expiry was already automatic (Phase 3). |
| Counter-notifications | The artist can answer with a signed statement, also after a takedown. Both sides see it; Barak decides. |
| Restrict recordings while serious disputes are investigated | A rights admin pauses the song: it stops everywhere, kept copies stop at the next check, and its royalties are held (Phase 6). A complaint alone does not pause a song, because one false report could silence an artist. |
| After a decision | Upheld: the song is taken down. Reversed: it returns only if every permission still holds. |
| Complete audit trail | `claim_events` for each case; `admin_audit_log` for everything, shown on the History page with who, when, and before and after. |

**Reports.** Catalogue size, cleared, pending and disputed songs, countries covered, agreements and those ending within 90 days, cases, plays online, offline and refused, royalties by month, paid and unpaid, earnings by artist and label, donations, running costs and the Fund. Each can be downloaded as a CSV file.

**Files.** `supabase/migrations/0019_claims_history_reports.sql` (live as `copyright_cases` and `history_and_reports`), `supabase/tests/claims.sql`, `supabase/functions/claims/`, `services/studio-web/`, `services/listener-web/app.js` (report link).

**Security notes.** The email and phone number of a person who complains are kept apart from the case, are seen only by rights admins, never enter the permanent history and can be removed. The artist sees the name and the complaint, nothing more. Reports are limited to 5 a day from one address and 200 a day in all. The older `copyright_reports` table was never used and is replaced by these cases.

**Acceptance.** 27 database checks (266 in all) and a complaint walked from report to decision by three people in a browser.

**Outstanding legal dependencies.** Barak sets no legal deadlines: the time allowed for answers, the wording of the declaration and of counter-notices, and where notices must be sent differ by country (for example the DMCA in the United States needs a registered agent) and need a lawyer. Barak has no email service, so nobody is notified: rights admins must look at the Cases page, and people who complain must keep their link.

## The eight phases together

Every phase is built, tested and live. What still stands between Barak and a public launch with modern artists is not code: a registered legal entity, a lawyer's review of the agreement, declarations and privacy notice, tax advice for payments, a payment account for donations, and an email service.
