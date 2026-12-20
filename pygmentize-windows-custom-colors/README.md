# Highlight JSON in a Windows terminal with a custom Pygments palette

For a REST API demo I piped JSON into a Python script. I wanted bright values, subdued keys and barely visible punctuation. My Windows console needed ANSICON for color at the time. A terminal with ANSI support can display the escape sequences directly.

![Default terminal colors](before.png)

Save the following as `color.py` with [Pygments](https://pygments.org/) installed.

```python
import sys
from pygments import highlight
from pygments.lexers import JsonLexer
from pygments.formatters import TerminalFormatter
from pygments.token import Keyword, Name, Comment, String, Error, Number, Operator, Generic, Token, Whitespace


# https://github.com/nex3/pygments/blob/master/pygments/formatters/terminal.py
cs = {
    Token:              ('darkgray', 'darkgray'),

    Whitespace:         ('', ''),
    Comment:            ('', ''),
    Comment.Preproc:    ('', ''),
    Keyword:            ('white', 'white'),
    Keyword.Type:       ('', ''),
    Operator.Word:      ('', ''),
    Name.Builtin:       ('', ''),
    Name.Function:      ('', ''),
    Name.Namespace:     ('', ''),
    Name.Class:         ('', ''),
    Name.Exception:     ('', ''),
    Name.Decorator:     ('', ''),
    Name.Variable:      ('', ''),
    Name.Constant:      ('', ''),
    Name.Attribute:     ('', ''),
    Name.Tag:           ('lightgray', 'lightgray'),
    String:             ('yellow', 'yellow'),
    Number:             ('fuchsia', 'fuchsia'),

    Generic.Deleted:    ('', ''),
    Generic.Inserted:   ('', ''),
    Generic.Heading:    ('', ''),
    Generic.Subheading: ('', ''),
    Generic.Error:      ('', ''),

    Error:              ('', ''),
}

#data = '{"foo": "bar", "ing": 2, "bool": false}'
data = ''.join(sys.stdin.readlines())

print(highlight(data, JsonLexer(), TerminalFormatter(colorscheme=cs)))
```

```powershell
Get-Content -Raw response.json | python color.py
```

![Custom terminal colors](after.png)

The formatter changes display only. Keep the original JSON for downstream commands.
