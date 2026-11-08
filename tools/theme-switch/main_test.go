package main

import (
	"bytes"
	"os"
	"path/filepath"
	"strings"
	"testing"
)

func TestSelection(t *testing.T) {
	for input, want := range map[string]string{"1": "catppuccin-mocha", "Catppuccin Mocha": "catppuccin-mocha", "mocha": "catppuccin-mocha", "2": "nature", " Nature ": "nature"} {
		got, err := selectTheme(input)
		if err != nil || got != want {
			t.Fatalf("selectTheme(%q) = %q, %v", input, got, err)
		}
	}
	if _, err := selectTheme("nature; touch /tmp/unwanted"); err == nil {
		t.Fatal("accepted an unknown theme")
	}
}

func TestRun(t *testing.T) {
	dir := t.TempDir()
	stub := "#!/bin/sh\n[ \"$OMARCHY_THEME_WAIT\" = 1 ] || exit 2\nprintf '%s\\n' \"$@\"\n"
	if err := os.WriteFile(filepath.Join(dir, "omarchy"), []byte(stub), 0700); err != nil {
		t.Fatal(err)
	}
	t.Setenv("PATH", dir)
	var out bytes.Buffer
	if err := run(nil, strings.NewReader("2\n"), &out, &out); err != nil {
		t.Fatal(err)
	}
	if !strings.Contains(out.String(), "theme\nset\nnature\n") {
		t.Fatal(out.String())
	}
	if err := os.WriteFile(filepath.Join(dir, "omarchy"), []byte("#!/bin/sh\nexit 7\n"), 0700); err != nil {
		t.Fatal(err)
	}
	if err := run([]string{"mocha"}, strings.NewReader(""), &out, &out); err == nil {
		t.Fatal("ignored Omarchy failure")
	}
	if err := run(nil, strings.NewReader("q\n"), &out, &out); err != nil {
		t.Fatal(err)
	}
}
