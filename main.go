package main

import (
	"bytes"
	"encoding/json"
	"errors"
	"flag"
	"fmt"
	"io"
	"os"
	"path/filepath"
	"strconv"
	"syscall"
)

func main() {
	var savePath string
	flag.StringVar(&savePath, "save", "", "đường dẫn đến file save solo")
	flag.Usage = func() {
		fmt.Fprintf(flag.CommandLine.Output(), "Cách dùng: %s [-save đường_dẫn] [gold]\n", os.Args[0])
		fmt.Fprintln(flag.CommandLine.Output(), "Bỏ qua số gold để xem giá trị đang lưu. Khi chỉnh, giữ game mở ở menu chính rồi đổi profile để nạp lại save.")
		flag.PrintDefaults()
	}
	flag.Parse()

	if err := run(savePath, flag.Args()); err != nil {
		fmt.Fprintln(os.Stderr, "Lỗi:", err)
		os.Exit(1)
	}
}

func run(path string, args []string) error {
	var newGold int64
	switch len(args) {
	case 0:
	case 1:
		value, err := strconv.ParseInt(args[0], 10, 32)
		if err != nil || value < 0 {
			return errors.New("nhập số gold nguyên từ 0 đến 2147483647")
		}
		newGold = value
	default:
		return errors.New("chỉ nhập một số gold")
	}

	var profileID int32
	if path == "" {
		home, err := os.UserHomeDir()
		if err != nil {
			return err
		}
		path, profileID, err = activeSavePath(home)
		if err != nil {
			return err
		}
		fmt.Printf("Save Profile %d\n", profileID)
	}
	file, err := os.Open(path)
	if err != nil {
		if errors.Is(err, os.ErrNotExist) {
			return fmt.Errorf("không tìm thấy run solo đang lưu tại %q", path)
		}
		return err
	}
	defer file.Close()
	if len(args) == 1 {
		// Giữ khóa trên inode gốc đến khi đổi tên xong. Lệnh khác mở
		// cùng inode sẽ thất bại hoặc thấy đường dẫn đã đổi khi kiểm tra.
		if err := syscall.Flock(int(file.Fd()), syscall.LOCK_EX|syscall.LOCK_NB); err != nil {
			return fmt.Errorf("không khóa được file save: %w", err)
		}
	}
	info, err := file.Stat()
	if err != nil {
		return err
	}
	if !info.Mode().IsRegular() {
		return errors.New("file save phải là file thường")
	}
	original, err := io.ReadAll(file)
	if err != nil {
		return err
	}

	current, start, end, err := goldField(original)
	if err != nil {
		return err
	}
	if len(args) == 0 {
		fmt.Printf("Gold trong save: %d\n", current)
		return nil
	}
	if current != newGold {
		edited := make([]byte, 0, len(original)+10)
		edited = append(edited, original[:start]...)
		edited = strconv.AppendInt(edited, newGold, 10)
		edited = append(edited, original[end:]...)
		backup, err := replaceSave(path, info, original, edited)
		if err != nil {
			return err
		}
		fmt.Printf("Gold: %d → %d\nSao lưu: %s\n", current, newGold, backup)
	}
	fmt.Printf("Gold đã lưu: %d\n", newGold)
	if profileID != 0 {
		fmt.Printf("Trong game, chọn một Save Profile khác rồi chọn lại Save Profile %d. Sau đó bấm Continue.\n", profileID)
	}
	return nil
}

func activeSavePath(home string) (path string, profileID int32, err error) {
	steamDir := filepath.Join(home, "Library", "Application Support", "SlayTheSpire2", "steam")
	profiles, err := filepath.Glob(filepath.Join(steamDir, "*", "profile.save"))
	if err != nil {
		return "", 0, err
	}
	switch len(profiles) {
	case 0:
		return "", 0, errors.New("không tìm thấy profile Steam; dùng -save để chỉ định file save")
	case 1:
	default:
		return "", 0, errors.New("tìm thấy nhiều tài khoản Steam; dùng -save để chọn file save")
	}

	data, err := os.ReadFile(profiles[0])
	if err != nil {
		return "", 0, err
	}
	var profile struct {
		LastProfileID int32 `json:"last_profile_id"`
	}
	if err := json.Unmarshal(data, &profile); err != nil || profile.LastProfileID <= 0 {
		return "", 0, errors.New("không đọc được profile đang chọn; dùng -save để chỉ định file save")
	}
	return filepath.Join(filepath.Dir(profiles[0]), fmt.Sprintf("profile%d", profile.LastProfileID),
		"saves", "current_run.save"), profile.LastProfileID, nil
}

func goldField(data []byte) (gold int64, start, end int, err error) {
	if !json.Valid(data) {
		return 0, 0, 0, errors.New("file save không phải JSON hợp lệ")
	}
	playersStart, playersEnd, err := objectField(data, "players")
	if err != nil {
		return 0, 0, 0, err
	}
	players := json.NewDecoder(bytes.NewReader(data[playersStart:playersEnd]))
	open, err := players.Token()
	if err != nil || open != json.Delim('[') || !players.More() {
		return 0, 0, 0, errors.New("file save thiếu dữ liệu người chơi")
	}
	var player json.RawMessage
	if err := players.Decode(&player); err != nil {
		return 0, 0, 0, err
	}
	playerStart := playersStart + int(players.InputOffset()) - len(player)
	if players.More() {
		return 0, 0, 0, errors.New("trainer chỉ hỗ trợ run solo")
	}
	start, end, err = objectField(player, "gold")
	if err != nil {
		return 0, 0, 0, err
	}
	gold, err = strconv.ParseInt(string(player[start:end]), 10, 32)
	if err != nil || gold < 0 {
		return 0, 0, 0, errors.New("gold trong file save không hợp lệ")
	}
	return gold, playerStart + start, playerStart + end, nil
}

// objectField finds the byte range of a direct JSON field. Keeping the range
// lets the editor preserve the original encoding of every other field.
func objectField(data []byte, name string) (start, end int, err error) {
	decoder := json.NewDecoder(bytes.NewReader(data))
	open, err := decoder.Token()
	if err != nil || open != json.Delim('{') {
		return 0, 0, errors.New("cấu trúc file save không hợp lệ")
	}
	for decoder.More() {
		key, err := decoder.Token()
		if err != nil {
			return 0, 0, err
		}
		var value json.RawMessage
		if err := decoder.Decode(&value); err != nil {
			return 0, 0, err
		}
		if key == name {
			if end != 0 {
				return 0, 0, fmt.Errorf("file save có nhiều trường %q", name)
			}
			end = int(decoder.InputOffset())
			start = end - len(value)
		}
	}
	if end == 0 {
		return 0, 0, fmt.Errorf("file save thiếu trường %q", name)
	}
	return start, end, nil
}

func replaceSave(path string, info os.FileInfo, original, edited []byte) (string, error) {
	dir := filepath.Dir(path)
	base := filepath.Base(path)
	staged, err := writeTemp(dir, "."+base+".trainer-tmp-*", edited, info.Mode().Perm())
	if err != nil {
		return "", err
	}
	defer os.Remove(staged)

	backup, err := writeTemp(dir, base+".trainer-backup-*", original, 0600)
	if err != nil {
		return "", err
	}
	latestInfo, err := os.Lstat(path)
	if err != nil {
		return "", fmt.Errorf("không đọc được file save; bản sao lưu tại %s: %w", backup, err)
	}
	latest, err := os.ReadFile(path)
	if err != nil {
		return "", fmt.Errorf("không đọc được file save; bản sao lưu tại %s: %w", backup, err)
	}
	if !os.SameFile(info, latestInfo) || !bytes.Equal(original, latest) {
		return "", fmt.Errorf("file save đã thay đổi; chạy lại từ menu chính. Bản sao lưu: %s", backup)
	}
	if err := os.Rename(staged, path); err != nil {
		return "", fmt.Errorf("không ghi được file save; bản sao lưu tại %s: %w", backup, err)
	}
	return backup, nil
}

func writeTemp(dir, pattern string, data []byte, mode os.FileMode) (string, error) {
	file, err := os.CreateTemp(dir, pattern)
	if err != nil {
		return "", err
	}
	path := file.Name()
	defer file.Close()
	defer func() {
		if err != nil {
			os.Remove(path)
		}
	}()

	if _, err = file.Write(data); err != nil {
		return "", err
	}
	if err = file.Chmod(mode); err != nil {
		return "", err
	}
	if err = file.Sync(); err != nil {
		return "", err
	}
	if err = file.Close(); err != nil {
		return "", err
	}
	return path, nil
}
