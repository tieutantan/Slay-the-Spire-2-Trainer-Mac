package main

import (
	"fmt"
	"os"
	"path/filepath"
	"strconv"
	"testing"
)

func TestGoldFieldPreservesSaveFormatting(t *testing.T) {
	const original = `{
  "history": {"gold": 42},
  "players": [
    {"gold": 80, "other": 12}
  ]
}
`
	const want = `{
  "history": {"gold": 42},
  "players": [
    {"gold": 999, "other": 12}
  ]
}
`
	gold, start, end, err := goldField([]byte(original))
	if err != nil {
		t.Fatal(err)
	}
	if gold != 80 {
		t.Fatalf("got %d gold, want 80", gold)
	}
	if got := original[:start] + "999" + original[end:]; got != want {
		t.Fatalf("updated save differs beyond the gold value:\n%s", got)
	}
}

func TestRunUpdatesOnlySelectedProfile(t *testing.T) {
	home := t.TempDir()
	support := filepath.Join(home, "Library", "Application Support")
	game := filepath.Join(support, "SlayTheSpire2", "steam", "76561197960265770")

	write := func(path, data string) {
		t.Helper()
		if err := os.MkdirAll(filepath.Dir(path), 0700); err != nil {
			t.Fatal(err)
		}
		if err := os.WriteFile(path, []byte(data), 0600); err != nil {
			t.Fatal(err)
		}
	}
	read := func(path string) string {
		t.Helper()
		data, err := os.ReadFile(path)
		if err != nil {
			t.Fatal(err)
		}
		return string(data)
	}
	pathFor := func(id int) string {
		return filepath.Join(game, fmt.Sprintf("profile%d", id), "saves", "current_run.save")
	}
	selectProfile := func(id int) {
		write(filepath.Join(game, "profile.save"), fmt.Sprintf(`{"last_profile_id":%d}`, id))
	}
	save := func(gold int) string {
		return fmt.Sprintf(`{"players":[{"gold":%d}]}`, gold)
	}

	const originalGold = 80
	wantGold := []int{originalGold, originalGold, originalGold}
	for id := 1; id <= 3; id++ {
		write(pathFor(id), save(originalGold))
	}
	for _, selected := range []int{2, 3, 1} {
		selectProfile(selected)
		path, id, err := activeSavePath(home)
		if err != nil {
			t.Fatal(err)
		}
		if int(id) != selected || path != pathFor(selected) {
			t.Fatalf("got profile %d, %s; want profile %d, %s", id, path, selected, pathFor(selected))
		}
		newGold := 900 + selected
		if err := run(path, []string{strconv.Itoa(newGold)}); err != nil {
			t.Fatal(err)
		}
		wantGold[selected-1] = newGold
		for id, want := range wantGold {
			path := pathFor(id + 1)
			if got := read(path); got != save(want) {
				t.Errorf("%s = %s, want %s", path, got, save(want))
			}
		}
	}

	selectProfile(2)
	if err := os.Remove(pathFor(2)); err != nil {
		t.Fatal(err)
	}
	path, _, err := activeSavePath(home)
	if err != nil {
		t.Fatal(err)
	}
	if err := run(path, []string{"999"}); err == nil {
		t.Fatal("expected an error for a selected profile without a local run")
	}
}
