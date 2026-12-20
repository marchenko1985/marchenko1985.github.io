# Define custom xUnit v2 category attributes with a trait discoverer

I wanted a shorter form of `[Trait("Category", "Sample")]`. The v2 trait attribute was sealed. My custom attribute implements `ITraitAttribute` and its discoverer turns the constructor argument into a key-value pair.

```csharp
using System;
using System.Collections.Generic;
using System.Linq;
using Xunit;
using Xunit.Abstractions;
using Xunit.Sdk;
using XunitCategoriesSample.Traits;

namespace XunitCategoriesSample.Traits
{
	public class CategoryDiscoverer : ITraitDiscoverer
	{
		public const string KEY = "Category";

		public IEnumerable<KeyValuePair<string, string>> GetTraits(IAttributeInfo traitAttribute)
		{
			var ctorArgs = traitAttribute.GetConstructorArguments().ToList();
			yield return new KeyValuePair<string, string>(KEY, ctorArgs[0].ToString());
		}
	}

	//NOTICE: Take a note that you must provide appropriate namespace here
	[TraitDiscoverer("XunitCategoriesSample.Traits.CategoryDiscoverer", "XunitCategoriesSample")]
	[AttributeUsage(AttributeTargets.Method, AllowMultiple = true)]
	public class CategoryAttribute : Attribute, ITraitAttribute
	{
		public CategoryAttribute(string category) { }
	}
}

namespace XunitCategoriesSample
{
	public class Class1
	{
		[Fact]
		[Category("Jobsearcher")]
		public void PassingTest()
		{
			Assert.Equal(4, Add(2, 2));
		}

		[Fact]
		[Category("Employer")]
		public void FailingTest()
		{
			Assert.Equal(5, Add(2, 2));
		}

		int Add(int x, int y)
		{
			return x + y;
		}
	}
}
```

The strings in `TraitDiscoverer` must match the discoverer’s fully qualified name and assembly. Check the discovered traits in the runner after renaming either. A fixed category such as `[JobsearcherTrait]` can use its own discoverer without constructor arguments.

```csharp
public class JobsearcherTraitDiscoverer : ITraitDiscoverer
{
	public const string VALUE = "Jobsearcher";

	public IEnumerable<KeyValuePair<string, string>> GetTraits(IAttributeInfo traitAttribute)
	{
		yield return new KeyValuePair<string, string>(CategoryDiscoverer.KEY, VALUE);
	}
}

[TraitDiscoverer("XunitCategoriesSample.Traits.JobsearcherTraitDiscoverer", "XunitCategoriesSample")]
[AttributeUsage(AttributeTargets.Method, AllowMultiple = true)]
public class JobsearcherTraitAttribute : Attribute, ITraitAttribute
{
	public JobsearcherTraitAttribute()
	{
	}
}
```

See [the xUnit discussion](https://github.com/xunit/xunit/issues/394) and [trait extensibility sample](https://github.com/xunit/samples.xunit/tree/master/TraitExtensibility).
