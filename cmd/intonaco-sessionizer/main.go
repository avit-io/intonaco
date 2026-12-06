// Command intonaco-sessionizer: Primeagen's tmux-sessionizer, with Emacs.
//
// It picks a project with fzf (or takes it as an argument) and brings the
// terminal into its tmux session, creating it if needed. A new session has
// two windows:
//
//	editor  emacsclient connected to the daemon named like the session
//	shell   a shell at the project root
//
// The daemon is named like the session: closing the window does not lose the
// buffers, and every project has its own Emacs, as every project has its own
// nvim.
//
// Configuration from the environment:
//
//	INTONACO_PROJECTS  roots separated by ":" (default ~/projects:~/work)
//	INTONACO_EDITOR    command of the editor window; {session} is
//	                   replaced (default: emacsclient -s {session} -t -a '' .)
//
// SCALPELLO_PROJECTS and SCALPELLO_EDITOR, the names from before, still hold.
package main

import (
	"errors"
	"fmt"
	"os"
	"os/exec"
	"path/filepath"
	"sort"
	"strings"
)

const (
	defaultRoots  = "~/projects:~/work"
	defaultEditor = "emacsclient -s {session} -t -a '' ."
)

func main() {
	if err := run(os.Args[1:]); err != nil {
		fmt.Fprintln(os.Stderr, "intonaco-sessionizer:", err)
		os.Exit(1)
	}
}

func run(args []string) error {
	home, err := os.UserHomeDir()
	if err != nil {
		return err
	}

	var dir string
	if len(args) > 0 {
		dir, err = filepath.Abs(expand(args[0], home))
		if err != nil {
			return err
		}
	} else {
		candidates := projects(roots(envOr("INTONACO_PROJECTS", "SCALPELLO_PROJECTS"), home))
		if len(candidates) == 0 {
			return errors.New("no project found: set INTONACO_PROJECTS")
		}
		dir, err = choose(candidates)
		if err != nil || dir == "" {
			return err // cancelled in fzf: leave quietly
		}
	}

	name := sessionName(dir)
	state := State{
		InsideTmux: os.Getenv("TMUX") != "",
		Exists:     exec.Command("tmux", "has-session", "-t="+name).Run() == nil,
	}
	editor := envOr("INTONACO_EDITOR", "SCALPELLO_EDITOR")
	if editor == "" {
		editor = defaultEditor
	}

	for _, step := range Plan(state, name, dir, editor) {
		cmd := exec.Command("tmux", step...)
		cmd.Stdin, cmd.Stdout, cmd.Stderr = os.Stdin, os.Stdout, os.Stderr
		if err := cmd.Run(); err != nil {
			return fmt.Errorf("tmux %s: %w", strings.Join(step, " "), err)
		}
	}
	return nil
}

// State is what must be known of tmux to decide what to do.
type State struct {
	InsideTmux bool // the command runs inside a tmux client
	Exists     bool // the project's session is already there
}

// Plan returns the tmux invocations, in order. It is a pure function: all the
// logic is here, and is tested without tmux.
func Plan(s State, name, dir, editor string) [][]string {
	var steps [][]string
	if !s.Exists {
		editorCommand := strings.ReplaceAll(editor, "{session}", name) +
			`; exec "${SHELL:-sh}"` // once Emacs is closed, a shell remains
		steps = append(steps,
			[]string{"new-session", "-d", "-s", name, "-c", dir, "-n", "editor", editorCommand},
			[]string{"new-window", "-d", "-t", name + ":", "-n", "shell", "-c", dir},
		)
	}
	if s.InsideTmux {
		steps = append(steps, []string{"switch-client", "-t", name})
	} else {
		steps = append(steps, []string{"attach-session", "-t", name})
	}
	return steps
}

// sessionName derives the name of the session (and of the daemon) from the
// directory. tmux does not accept "." and ":" in names; it uses them as
// separators.
func sessionName(dir string) string {
	base := filepath.Base(filepath.Clean(dir))
	return strings.NewReplacer(".", "_", ":", "_").Replace(base)
}

// roots splits the environment variable and expands "~".
func roots(value, home string) []string {
	if strings.TrimSpace(value) == "" {
		value = defaultRoots
	}
	var out []string
	for _, r := range strings.Split(value, ":") {
		if r = strings.TrimSpace(r); r != "" {
			out = append(out, expand(r, home))
		}
	}
	return out
}

func expand(path, home string) string {
	if path == "~" {
		return home
	}
	if strings.HasPrefix(path, "~/") {
		return filepath.Join(home, path[2:])
	}
	return path
}

// projects lists the direct (non-hidden) subdirectories of every root.
// Roots that do not exist are skipped.
func projects(roots []string) []string {
	var out []string
	for _, r := range roots {
		entries, err := os.ReadDir(r)
		if err != nil {
			continue
		}
		for _, e := range entries {
			if e.IsDir() && !strings.HasPrefix(e.Name(), ".") {
				out = append(out, filepath.Join(r, e.Name()))
			}
		}
	}
	sort.Strings(out)
	return out
}

// choose hands the candidates to fzf and returns the chosen line.
func choose(candidates []string) (string, error) {
	if _, err := exec.LookPath("fzf"); err != nil {
		return "", errors.New("fzf must be on the PATH (or pass the directory as an argument)")
	}
	cmd := exec.Command("fzf", "--prompt", "project> ", "--height", "100%", "--reverse")
	cmd.Stdin = strings.NewReader(strings.Join(candidates, "\n"))
	cmd.Stderr = os.Stderr
	out, err := cmd.Output()
	var exit *exec.ExitError
	if errors.As(err, &exit) && (exit.ExitCode() == 1 || exit.ExitCode() == 130) {
		return "", nil // no choice, or Esc
	}
	return strings.TrimSpace(string(out)), err
}

// envOr is the first of the variables that is set.
func envOr(names ...string) string {
	for _, n := range names {
		if v := os.Getenv(n); v != "" {
			return v
		}
	}
	return ""
}
