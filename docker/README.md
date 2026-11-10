# Agents

Docker Agent-configs. Start ze met de fish-commando's hieronder.

| Bestand | Agents | Model |
| --- | --- | --- |
| `translate-agent.yml` | `indonesian` (standaard, A1), `dutch`, `english`. Elke agent vertaalt naar zijn eigen taal | Gemini |
| `work-agent.yml` | `root` (routeert), `calendar`, `todo`, `docs`, `clockify`, `notes`, `mail`, `proofread`, `daystart` | llama.cpp, behalve `docs` en `proofread` (Gemini) |
| `drive-agent.yml` | Google Drive raadplegen, dubbelen vinden, hernoemen en ordenen via `rclone` | Model Runner (`ai/gemma4:E4B`) |

## Fish-commando's

`agent-work`, `agent-translate`, `agent-dutch`, `agent-english`, `agent-drive`, `llama-up`, `llama-down`. Ze staan in `~/.dotfiles/common/fish/.config/fish/conf.d/agents.fish`. Extra opties worden doorgegeven, bijvoorbeeld `agent-work --hide-tool-results`. `agent-work` start de llama-server zelf als die niet draait.

## work

| Agent | Doet |
| --- | --- |
| `calendar` | Je eigen agenda (`rick.daalhuizen@flux.be`), alleen lezen |
| `todo` | Taken lezen, toevoegen en afvinken in macOS Reminders |
| `docs` | Bedrijfsdocs in Notion opzoeken, alleen lezen (OAuth bij eerste gebruik) |
| `clockify` | Timer starten of stoppen, uren loggen, rapporten |
| `notes` | Obsidian-vault Flux: zoeken, lezen, aanmaken en toevoegen, ook de daily note |
| `mail` | Mail.app (account Google): lezen, zoeken, sorteren, naar de prullenbak. Nooit versturen |
| `proofread` | Spelling en grammatica fixen in jouw stijl (US English, Vlaams, Indonesisch) |
| `daystart` | Agenda van vandaag, open taken en 3 ongelezen mails |

Slash-commando's in de TUI: `/daystart`, `/calendar`, `/todo`, `/docs`, `/clockify`, `/notes`, `/mail`, `/proofread`.

Schrijfacties (`add`, `complete`, `trash_mail`, `move_mail`, `log_past_time`, enzovoort) vragen om bevestiging. Gebruik `--yolo` niet met `mail`.

## Setup

- **Keys** staan in de macOS Keychain, via `~/.config/cagent/config.yaml` (`credential_helper`). Toevoegen:
  ```
  security add-generic-password -a rick -s GOOGLE_API_KEY -w
  security add-generic-password -a rick -s CLOCKIFY_API_KEY -w
  ```
- **llama.cpp:** `brew install llama.cpp`. Het model ligt in `~/.local/share/llama/qwen3.5-4b.gguf`. Handmatig starten: `llama-up`, stoppen: `llama-down`.
- **Tools:** `brew install ical-buddy` (agenda), de `obsidian` CLI, en `rclone` voor `drive` (`rclone config`, remote `gdrive`).
- **Model Runner** (alleen `drive`): `docker desktop enable model-runner` en `docker model pull ai/gemma4:E4B`.

## Opmerkingen voor het schrijven van agents

- De commando's draaien in je eigen shell (fish). Dus geen `VAR=x cmd`, geen `{ }`, geen heredocs en geen `$VAR` in de `cmd` van een script-tool. Gebruik `~`, `env VAR="$arg" cmd` of een los `sh`-script.
- Testen: `docker agent run <bestand> --exec --yolo "<vraag>"`. Een `--dry-run` vangt fouten in tools niet.
