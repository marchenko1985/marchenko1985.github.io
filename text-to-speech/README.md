# Read a notification aloud on macOS or in a browser

For a short reminder I usually use the system voice.

```bash
say "Hello World"
```

In a browser, call this from a button so the user chooses when playback starts.

```javascript
speechSynthesis.speak(new SpeechSynthesisUtterance('Hello World'))
```

For longer notifications I tried separating the text from the delivery style. In the first version Gemini wrote the announcement and Murf rendered it. The second used a text model and `gpt-4o-mini-tts` with a voice and spoken delivery instructions. The same voice could sound calm or dramatic depending on the requested pace and pauses.

The archive retains both MP3s. The static site does not publish audio files. The [PowerShell experiment](openai.ps1) contains the style prompts, writes a unique temporary MP3 and plays it with `afplay`. It calls paid services when configured. Use synthetic text when trying voices and remove the temporary audio after listening.

Sesame was another candidate at the time. I did not test an API integration.
