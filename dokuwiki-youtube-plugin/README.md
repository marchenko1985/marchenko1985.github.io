# How a DokuWiki syntax plugin recognized YouTube links

The 2010 plugin recognized a bracketed watch URL such as `[[http://www.youtube.com/watch?v=VIDEO_ID]]`. The lexer called `handle`, which passed the match to `render`. Only the XHTML renderer produced output.

The original renderer interpolated the entire query suffix into a Flash object. Flash has been retired, and a query suffix can contain more than the video ID. This excerpt keeps the old plugin structure but limits the input and emits a regular video link. The spelling `substition` comes from the historical DokuWiki API.

```php
<?php
/**
    * YouTubeLink Plugin: Converts youtube links
    *
    * @license    GPL 2 (http://www.gnu.org/licenses/gpl.html)
    * @author     Marchenko Alexandr <author@example.com>
    */

// must be run within Dokuwiki
if(!defined('DOKU_INC')) die();

if(!defined('DOKU_PLUGIN')) define('DOKU_PLUGIN',DOKU_INC.'lib/plugins/');
require_once(DOKU_PLUGIN.'syntax.php');

/**
    * All DokuWiki plugins to extend the parser/rendering mechanism
    * need to inherit from this class
    */
class syntax_plugin_my extends DokuWiki_Syntax_Plugin {
    /**
        * return some info
        */
    function getInfo(){
        return array(
            'author' => 'Marchenko Alexandr',
            'email'  => 'author@example.com',
            'date'   => '2010-04-16',
            'name'   => 'YouTubeLink Plugin',
            'desc'   => 'Converts youtube links',
            'url'    => 'http://dokuwiki.org/plugin:info',
        );
    }

    /**
        * What kind of syntax are we?
        */
    function getType(){
        return 'substition';
    }

    /**
        * What about paragraphs?
        */
    function getPType(){
        return 'block';
    }

    /**
        * Where to sort in?
        */
    function getSort(){
        return 285;
    }

    function connectTo($mode) {
        $this->Lexer->addSpecialPattern(
            '\[\[https?://www\.youtube\.com/watch\?v=[A-Za-z0-9_-]{11}\]\]',
            $mode, 'plugin_my'
        );
    }

    function handle($match, $state, $pos, &$handler) {
        return substr($match, -13, 11);
    }

    function render($format, &$renderer, $id) {
        if ($format !== 'xhtml') return false;
        if (!preg_match('/^[A-Za-z0-9_-]{11}$/D', $id)) return false;
        $renderer->doc .= '<a href="https://www.youtube.com/watch?v='
            . $id . '">Watch on YouTube</a>';
        return true;
    }
}
```

The ID extraction depends on the closing `]]` and the exact eleven-character match. Short links, timestamps and extra parameters fall outside this syntax.
