package notify

import (
	"fmt"
	"os"
	"path/filepath"
	"strings"

	"github.com/aymerick/raymond"
)

// Templates holds the Handlebars templates in templates/*.hbs, keyed by file name without extension.
type Templates struct {
	byName map[string]*raymond.Template
}

func LoadTemplates(dir string) (*Templates, error) {
	files, err := filepath.Glob(filepath.Join(dir, "*.hbs"))
	if err != nil {
		return nil, err
	}
	t := &Templates{byName: map[string]*raymond.Template{}}
	for _, f := range files {
		src, err := os.ReadFile(f)
		if err != nil {
			return nil, err
		}
		tpl, err := raymond.Parse(string(src))
		if err != nil {
			return nil, fmt.Errorf("%s: %w", f, err)
		}
		t.byName[strings.TrimSuffix(filepath.Base(f), ".hbs")] = tpl
	}
	return t, nil
}

func (t *Templates) Render(name string, ctx map[string]any) (string, error) {
	tpl, ok := t.byName[name]
	if !ok {
		return "", fmt.Errorf("no template %q", name)
	}
	return tpl.Exec(ctx)
}
