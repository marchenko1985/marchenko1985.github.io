# Normalize inflected Russian words with the original pymorphy

Both `менеджерам` and `менеджеру` normalize to `менеджер` (manager). This Python 2 experiment used the original `pymorphy` package and its separate [Russian dictionary](https://bitbucket.org/kmike/pymorphy/downloads/) from `ru.sqlite-json.zip`. The extracted dictionary must match the path in `get_morph`.

```python
#!/usr/bin/env python
# -*- coding: utf-8 -*-

def normalize(word):
	from pymorphy import get_morph

	morph_ru = get_morph('dicts/ru') # path to extracted dictionary

	#word = u'менеджером'
	res = morph_ru.normalize(word.upper())

	for i in res:
		return i.lower()

if __name__ == "__main__":
	import argparse
	parser = argparse.ArgumentParser(description = 'Normalize word')
	parser.add_argument('word', help = 'word to normalize')
	args = parser.parse_args()
	print normalize(args.word.decode('utf-8'))
```

```text
$ ./normalize.py менеджерам
менеджер
$ ./normalize.py менеджеру
менеджер
```

The loop returns the first candidate and discards other possible readings. It returns `None` if there are no candidates. Keep the full result for ambiguous words. For comparison see [NLTK stemming](../nltk/README.md).
