# Where a C# rule list for English plurals breaks down

I saved a [C# inflection helper](Utils.cs) with `Pluralize(count, singular)`, `Singularize(word)` and `IsPlural(word)`. It handles invariant words such as “sheep”, irregular pairs such as “person” and “people”, then suffix rules such as “city” and “cities”.

The first regex match wins. Two problems in the original are easy to miss.

- The irregular pattern `ox` also matches inside `box`. It can turn “box” into “boxen” before the suffix rule gets a chance. Use exact whole-word lookups for exceptions.
- The suffix expression `(.*)fe?` isn’t anchored at the end. It can match the start of “file”. Even an anchored rule needs exceptions such as “roof”.

The old code relied on dictionary enumeration for rule priority. Use an ordered collection when precedence matters. For a small UI I’d store both forms explicitly. The helper also treats invariant words as plural, so `IsPlural("sheep")` can’t tell you the number of sheep.

[Original singularization example](http://lotsacode.wordpress.com/2010/03/05/singularization-pluralization-in-c/) · [Pluralization helper](http://mattgrande.wordpress.com/2009/10/28/pluralization-helper-for-c/)
