if (window.hljs) {
  hljs.registerAliases('gql', { languageName: 'graphql' });

  for (const block of document.querySelectorAll('article pre > code[class^="language-"]')) {
    const language = block.classList[0].slice('language-'.length);
    if (hljs.getLanguage(language)) hljs.highlightElement(block);
  }
}
