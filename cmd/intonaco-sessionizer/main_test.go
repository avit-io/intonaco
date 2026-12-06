package main

import (
	"os"
	"path/filepath"
	"reflect"
	"testing"
)

func TestSessionName(t *testing.T) {
	cases := map[string]string{
		"/home/a/projects/scalpello": "scalpello",
		"/home/a/projects/avit.io/":  "avit_io",
		"/home/a/odd:name":           "odd_name",
		"/home/a/.config":            "_config",
	}
	for in, want := range cases {
		if got := sessionName(in); got != want {
			t.Errorf("sessionName(%q) = %q, want %q", in, got, want)
		}
	}
}

func TestPlanNewSessionFromOutside(t *testing.T) {
	got := Plan(State{}, "scalpello", "/p/scalpello", "emacsclient -s {session} -t -a '' .")
	want := [][]string{
		{"new-session", "-d", "-s", "scalpello", "-c", "/p/scalpello", "-n", "editor",
			`emacsclient -s scalpello -t -a '' .; exec "${SHELL:-sh}"`},
		{"new-window", "-d", "-t", "scalpello:", "-n", "shell", "-c", "/p/scalpello"},
		{"attach-session", "-t", "scalpello"},
	}
	if !reflect.DeepEqual(got, want) {
		t.Fatalf("plan:\n%q\nwant:\n%q", got, want)
	}
}

func TestPlanExistingSessionFromInside(t *testing.T) {
	got := Plan(State{InsideTmux: true, Exists: true}, "x", "/p/x", "ed")
	want := [][]string{{"switch-client", "-t", "x"}}
	if !reflect.DeepEqual(got, want) {
		t.Fatalf("plan %q, want %q", got, want)
	}
}

func TestRoots(t *testing.T) {
	got := roots(" ~/a : /b ::", "/home/u")
	if want := []string{"/home/u/a", "/b"}; !reflect.DeepEqual(got, want) {
		t.Fatalf("roots = %q, want %q", got, want)
	}
	got = roots("", "/home/u")
	if want := []string{"/home/u/projects", "/home/u/work"}; !reflect.DeepEqual(got, want) {
		t.Fatalf("default roots = %q, want %q", got, want)
	}
}

func TestProjects(t *testing.T) {
	r := t.TempDir()
	for _, d := range []string{"b", "a", ".hidden"} {
		if err := os.Mkdir(filepath.Join(r, d), 0o755); err != nil {
			t.Fatal(err)
		}
	}
	if err := os.WriteFile(filepath.Join(r, "file"), nil, 0o644); err != nil {
		t.Fatal(err)
	}
	got := projects([]string{r, filepath.Join(r, "does-not-exist")})
	want := []string{filepath.Join(r, "a"), filepath.Join(r, "b")}
	if !reflect.DeepEqual(got, want) {
		t.Fatalf("projects = %q, want %q", got, want)
	}
}
