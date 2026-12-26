---
title: "System architecture"
short: Architecture
description: "How Pi, llama-swap and Strata work together, from a request in the terminal to inference on the GPU."
date: 2026-12-23 14:30:00 +0100
last_modified_at: "2026-12-26T22:46:00+01:00"
step: 2
permalink: /architecture/
---

{% include chapter.html %}

The environment runs on one Ubuntu desktop. **Pi** manages the coding session and executes tools. **Strata** runs the selected language model. With several models installed, **llama-swap** can start and stop Strata servers on demand so that only one large model occupies memory at a time.

## Components and data flow

Follow the arrows down for a request and up for the response. Each component is paired with the local resources it uses.

{% include local-architecture.html %}

### Pi and the working directory

[Pi](https://pi.dev/) is the agent harness. It maintains the conversation, tells the model which tools are available and runs tool calls with the access granted to the session. A developer can start Pi in an existing repository while keeping the model files and inference software elsewhere.

A tool call makes a round trip. For example, the model can request the contents of a source file. Pi reads the file using a local tool and includes the result in the next request. The model sees the returned text. The inference engine itself requires no access to the repository.

### The local HTTP endpoint

Pi sends a chat request to [llama-swap](https://github.com/mostlygeek/llama-swap) at `POST /v1/chat/completions` over the local loopback interface (`127.0.0.1`). Pi’s [provider configuration](https://github.com/earendil-works/pi/blob/main/packages/coding-agent/docs/models.md) sets the server address. The request contains a model name, messages, available tool definitions and any attached images.

The router looks up the server profile for the requested model. If a different model is running, llama-swap stops its server before starting the requested one. It then forwards the request and streams the response back to Pi.

Pi manages each agent’s role, conversation and tool permissions. Two agents can use the same model with different histories.

### Strata server and inference engine

The [Strata server](https://github.com/dlaszlo/strata/blob/main/terminal/serve/server.py) is a Python process. It applies the model’s chat template and converts the formatted messages into token IDs. For models with vision, an image encoder supplies numerical vectors for the image. Depending on the model, the encoder runs separately or inside the engine.

The server starts a **native executable** for the selected model. The two processes communicate over standard input and output. The engine loads the weights, processes the prompt and generates tokens using the available GPU memory and system RAM. The server decodes the tokens, interprets any tool calls and streams the response back to Pi.

## What stays in memory?

The models installed on disk can exceed the available memory by a wide margin. On the [reference desktop]({{ site.baseurl }}/introduction/#hardware-used-for-this-guide), a single active engine can use both GPUs. Other models remain on disk until requested.

Three kinds of data have different lifetimes.

| Data | Owner | After a model switch |
|---|---|---|
| Conversation and tool results | Pi | Available for the next request in that session. |
| Model weights | Inference engine | The files stay on disk. The engine loads them again when it starts. |
| Computed prompt state | Inference engine | Usually released on exit. A compatible checkpoint can restore part of it. |

The distinction matters for long conversations. Resending the messages preserves the context, but processing thousands of tokens again costs time. The [checkpoint example]({{ site.baseurl }}/setup/checkpoints/#a-measured-example) measures how much of that work the engine can reuse.

## Installation order

The installation starts with the inference engine at the bottom of the diagram.

1. **[Build the engine]({{ site.baseurl }}/setup/strata/).** Check the executable and its runtime libraries.
2. **[Prepare the models]({{ site.baseurl }}/setup/model-files/#choose-a-download-list).** One is enough for a direct server test. The switching example uses Nano and Qwen4. Verify each model’s files and, where supported, its image encoder.
3. **[Configure the Strata server]({{ site.baseurl }}/setup/server-basics/).** Send a request directly to the local HTTP endpoint and check the response.
4. **[Prepare checkpoint storage]({{ site.baseurl }}/setup/checkpoints/).** Create one private directory for the models that share the router.
5. **[Configure llama-swap]({{ site.baseurl }}/setup/llama-swap/).** Switch between models, then [test checkpoint restoration]({{ site.baseurl }}/setup/switch-test/) with the same configuration.
6. **[Install Pi]({{ site.baseurl }}/setup/pi/) and [connect it to llama-swap]({{ site.baseurl }}/setup/pi-models/).** Verify a chat response and a read-only tool call from a project directory.
7. **Add [web search]({{ site.baseurl }}/setup/pi-web-search/), [checkpoint management]({{ site.baseurl }}/setup/pi-checkpoints/) or [live metrics]({{ site.baseurl }}/setup/pi-status/) as needed.** Each works independently.
8. **Set up optional [subagents]({{ site.baseurl }}/setup/pi-subagents/).** Define the [team]({{ site.baseurl }}/setup/pi-team/) and [check delegation]({{ site.baseurl }}/setup/pi-team-test/) in a separate test directory.
9. **[Sandbox Pi with Bubblewrap]({{ site.baseurl }}/setup/pi-sandbox/).** Verify project access and session history before working in an existing checkout.
10. **Optional [phone access]({{ site.baseurl }}/setup/pi-mobile/).** Reattach to a terminal over SSH or use a mobile client.
