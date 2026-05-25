# Assets

Third-party assets used in **Expedition HQ**. Audio and splash art are registered in `Resources/` for export-safe loading.

## Splash

| Path | Usage |
|------|-------|
| `Resources/splash.png` | Splash screen artwork (via `ExpeditionSplashLibrary.tres`) |

## Audio layout

| Path | Usage |
|------|-------|
| `Audio/Music/music_Just_Over_the_Horizon.ogg` | Jukebox |
| `Audio/Music/music_New_Dawn.ogg` | Jukebox |
| `Audio/Music/music_North_Star.ogg` | Jukebox |
| `Audio/Music/music_Uncharted_Lands.ogg` | Jukebox |
| `Audio/SFX/sfx_end_day.ogg` | End Day |
| `Audio/SFX/sfx_reveal.ogg` | Tile charted (journal toast) |
| `Audio/SFX/sfx_scout.ogg` | Team dispatched |
| `Audio/SFX/sfx_discovery.ogg` | Positive reveal event |
| `Audio/SFX/sfx_low_supply.ogg` | Low supplies / negative event |
| `Audio/SFX/sfx_low_morale.ogg` | Low morale warning |
| `Audio/SFX/sfx_purchase_supplies.ogg` | Buy supplies / hire team |
| `Audio/SFX/sfx_victory.ogg` | World fully charted |

## Attributions

### Music (ElevenLabs)

Just Over the Horizon by Jazhikho -- https://elevenlabs.io/ -- License: ElevenLabs Standard License

New Dawn by Jazhikho -- https://elevenlabs.io/ -- License: ElevenLabs Standard License

North Star by Jazhikho -- https://elevenlabs.io/ -- License: ElevenLabs Standard License

Uncharted Lands by Jazhikho -- https://elevenlabs.io/ -- License: ElevenLabs Standard License

### Sound (Freesound)

Opening Folded Creased Paper/Map by tackbackward -- https://freesound.org/s/541254/ -- License: Creative Commons 0

writing-short-9 by newagesoup -- https://freesound.org/s/335519/ -- License: Creative Commons 0

Empty Cans Rattling by deleted_user_7146007 -- https://freesound.org/s/383674/ -- License: Creative Commons 0

Cash Register.wav by C-V -- https://freesound.org/s/534066/ -- License: Creative Commons 0

Male annoyance impatience sigh by gtrempe -- https://freesound.org/s/818593/ -- License: Creative Commons 0

heh interesting.wav by Reitanna -- https://freesound.org/s/351162/ -- License: Creative Commons 0

Multiple Footsteps over Wooden Bridge (WAV) by OBXJohn -- https://freesound.org/s/253092/ -- License: Creative Commons 0

Victory (short sting) by xkeril -- https://freesound.org/s/706753/ -- License: Creative Commons 0

## Export note

Do not load splash or audio via runtime directory scans. Register assets in `Resources/ExpeditionSplashLibrary.tres` and `Resources/ExpeditionAudioLibrary.tres` so Godot includes them in exports.
