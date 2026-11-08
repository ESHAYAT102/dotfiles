package main

import (
	"bufio"
	"fmt"
	"io"
	"os"
	"os/exec"
	"strings"
)

func selectTheme(value string) (string, error) {
	switch strings.ToLower(strings.TrimSpace(value)) {
	case "1", "catppuccin mocha", "catppuccin-mocha", "mocha":
		return "catppuccin-mocha", nil
	case "2", "nature":
		return "nature", nil
	default:
		return "", fmt.Errorf("choose Catppuccin Mocha or Nature")
	}
}

func run(args []string, in io.Reader, out, errOut io.Writer) error {
	value := strings.Join(args, " ")
	if value == "--help" || value == "-h" {
		fmt.Fprintln(out, "Usage: theme-switch [mocha|nature]\nRun without arguments to choose a theme. Enter q to cancel.")
		return nil
	}
	if len(args) == 0 {
		fmt.Fprint(out, "Choose a theme:\n  1. Catppuccin Mocha\n  2. Nature\n  q. Cancel\nChoice: ")
		scanner := bufio.NewScanner(in)
		if !scanner.Scan() {
			return scanner.Err()
		}
		value = scanner.Text()
	}
	if strings.EqualFold(strings.TrimSpace(value), "q") {
		return nil
	}
	theme, err := selectTheme(value)
	if err != nil {
		return err
	}
	cmd := exec.Command("omarchy", "theme", "set", theme)
	cmd.Stdin, cmd.Stdout, cmd.Stderr = in, out, errOut
	cmd.Env = append(os.Environ(), "OMARCHY_THEME_WAIT=1")
	if err := cmd.Run(); err != nil {
		return fmt.Errorf("Omarchy could not apply %s: %w", theme, err)
	}
	fmt.Fprintf(out, "Applied %s.\n", theme)
	return nil
}

func main() {
	if err := run(os.Args[1:], os.Stdin, os.Stdout, os.Stderr); err != nil {
		fmt.Fprintln(os.Stderr, "Error:", err)
		os.Exit(1)
	}
}
