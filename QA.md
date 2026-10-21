# OYAKON implementation and QA

- Native iOS 26 Liquid Glass controls; floating icon-only navigation, localized VoiceOver labels.
- Settings and source controls replace the drawer. Native source Pickers share one saved preference.
- English and formal Arabic, RTL layout, dark appearance; About credits Joseph Fiki.
- Existing animated OYAKON mark retained, with Reduce Motion support.
- Bundle ID remains `com.anianime.arabic`; favorites keys v3/v2/v1 retained.
- Provider-qualified favorites deduplicate legacy records. CI checks migration, persistence and provider isolation.
- Source changes invalidate pending search/genre work; discovery now rejects stale responses too.
- Playback implementation and HLS proxy are unchanged.
- Set `INFOPLIST_KEY_OYAKON_KOFI_URL` in `project.yml` to your verified `https://ko-fi.com/...` creator URL. An empty value disables donation. No creator URL was available in repository/chat context.

## Validation limits

CI builds the actual device app and packages an unsigned IPA. Automated core checks exercise saved-data behavior.
No physical iPhone or iOS simulator is available in the Windows authoring environment. Visual layout, RTL/Dynamic Type, source availability and live HLS playback still need device QA. Existing category API supports HiAnime only; the app explains this limitation and offers switching source.
