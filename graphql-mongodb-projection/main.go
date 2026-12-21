package main

import (
	"fmt"
	"github.com/graphql-go/graphql"
	"github.com/graphql-go/graphql/language/ast"
)

// This example has one concrete Movie type and only scalar stored fields.
// Include fields behind directives even if this request might skip them.
func projection(info graphql.ResolveInfo) (map[string]int, error) {
	columns := map[string]string{"id": "_id", "title": "title", "year": "year"}
	out := map[string]int{}
	seen := map[string]bool{}
	var walk func(*ast.SelectionSet) error
	walk = func(set *ast.SelectionSet) error {
		if set == nil {
			return fmt.Errorf("missing selection set")
		}
		for _, selection := range set.Selections {
			switch s := selection.(type) {
			case *ast.Field:
				name := s.Name.Value
				if name == "__typename" {
					continue
				}
				key, ok := columns[name]
				if !ok {
					return fmt.Errorf("no mapping for %s", name)
				}
				out[key] = 1
			case *ast.FragmentSpread:
				name := s.Name.Value
				if seen[name] {
					continue
				}
				seen[name] = true
				fragment, ok := info.Fragments[name]
				if !ok {
					return fmt.Errorf("missing fragment %s", name)
				}
				if err := walk(fragment.GetSelectionSet()); err != nil {
					return err
				}
			case *ast.InlineFragment:
				if err := walk(s.SelectionSet); err != nil {
					return err
				}
			default:
				return fmt.Errorf("unknown selection %T", selection)
			}
		}
		return nil
	}
	for _, field := range info.FieldASTs {
		if err := walk(field.SelectionSet); err != nil {
			return nil, err
		}
	}
	if len(out) == 0 {
		out["_id"] = 1
	} else if out["_id"] == 0 {
		out["_id"] = 0
	}
	return out, nil
}

func main() {
	movie := graphql.NewObject(graphql.ObjectConfig{Name: "Movie", Fields: graphql.Fields{
		"id": {Type: graphql.String}, "title": {Type: graphql.String}, "year": {Type: graphql.Int},
	}})
	query := graphql.NewObject(graphql.ObjectConfig{Name: "Query", Fields: graphql.Fields{
		"movies": {Type: graphql.NewList(movie), Resolve: func(p graphql.ResolveParams) (any, error) {
			fields, err := projection(p.Info)
			if err != nil {
				return nil, err
			}
			fmt.Println(len(p.Info.FieldASTs), fields)
			return []any{}, nil
		}},
	}})
	schema, err := graphql.NewSchema(graphql.SchemaConfig{Query: query})
	if err != nil {
		panic(err)
	}
	for _, q := range []string{
		"{ movies { display: title } }",
		"{ movies { ...Details } } fragment Details on Movie { id year }",
		"{ movies { ... on Movie { year } } }",
		"{ movies { title } movies { year } }",
		"{ movies { __typename } }",
	} {
		r := graphql.Do(graphql.Params{Schema: schema, RequestString: q})
		if len(r.Errors) > 0 {
			panic(r.Errors)
		}
	}
}
