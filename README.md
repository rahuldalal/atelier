# Atelier

Atelier is a macOS desktop prototype for designing jewellery in English and styling outfits with pieces from an eight-item sample inventory. It starts its Python backend automatically on a private localhost port.

![Atelier’s macOS inventory screen showing eight sample jewellery designs](docs/atelier-inventory.jpg)

## Run the prototype

Build Atelier using the instructions below, then open **Atelier.app** on macOS 15 or newer. Python 3.9 or newer must be available as `python3`. The fallback features work immediately with Python alone.

- In **Design a piece**, try “I’d like earrings for a wedding,” then answer the follow-up questions. Ask to change the metal, style or stone to revise the sketch.
- In **Style an outfit**, choose an outfit photo and click **Match this outfit**. Add a message such as “I want silver pieces under $100” to narrow the selection.
- Open **Inventory** to inspect the available sample pieces. Catalog prices are illustrative and in USD.

Drag the divider beside the preview pane to change its width. Click a photo, sketch, or catalog piece to open a resizable viewer. In the viewer, use Fit or zoom up to 300%. Photos are shown at up to 4,096 pixels on the longest side, limited by the original file. The sketch is drawn at the current zoom. Conversations and uploaded photos live in memory for the current session. A smaller photo copy is sent to the local backend for model processing.

## Run local models

Start [Ollama for macOS](https://docs.ollama.com/macos), or run `OLLAMA_NO_CLOUD=1 ollama serve` in a separate Terminal window. Atelier checks the local service at `127.0.0.1:11434`.

```sh
ollama pull qwen2.5:1.5b
ollama pull granite3.2-vision:2b
```

Once those downloads complete, choose **Check models** in Atelier. Qwen handles the jewellery conversation. Granite can use the outfit image and the filtered inventory to suggest matches with reasons. If the models are unavailable or return an invalid response, Atelier uses guided design and photo palette matching. The response footer shows the mode used.

By default the app uses [Qwen2.5 1.5B](https://ollama.com/library/qwen2.5:1.5b) and [Granite 3.2 Vision 2B](https://ollama.com/library/granite3.2-vision:2b). To select a different compatible local Ollama model, set `ATELIER_TEXT_MODEL` or `ATELIER_VISION_MODEL` when launching the app binary from Terminal. Photo styling uses the vision model when a photo is attached.

## Build from source

Install the Xcode command-line tools and run this command from the source directory. The build targets the architecture of the build machine.

```sh
bash build.sh
open Atelier.app
```

The SwiftUI app manages the conversation and photo preview. The Python standard-library service handles local model requests, validates model recommendations against `inventory.json`, and provides the fallback logic. Replace the sample catalog in `inventory.json` and rebuild to try inventory from your own collection.
