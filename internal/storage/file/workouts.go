package file

import (
	"crypto/rand"
	"errors"
	"fmt"
	"math/big"
	"os"
	"path/filepath"
	"sort"
	"strings"
	"sync"
	"time"

	"github.com/solargate/grom/internal/data"
	"github.com/solargate/grom/internal/storage/keys"
	"github.com/solargate/grom/internal/users"
	"github.com/solargate/grom/internal/workouts"
	"gopkg.in/yaml.v3"
)

const (
	workoutsSubdir    = "workouts"
	workoutIDLength   = workouts.WorkoutIDLength
	workoutIDAlphabet = "0123456789"
)

// Serialize metadata commits across stores opened on the same filesystem.
var workoutCommitMu sync.Mutex

type WorkoutsStore struct {
	dataDir string
	users   *UsersStore
}

func NewWorkoutsStore(dataDir string) *WorkoutsStore {
	return &WorkoutsStore{dataDir: dataDir}
}

func (s *WorkoutsStore) userDir(nickname string) string {
	return data.UserDir(s.dataDir, nickname)
}

func workoutBaseName(startDate time.Time, id string) string {
	return keys.WorkoutDirName(startDate, id)
}

func workoutFileName(startDate time.Time, id string) string {
	return workoutBaseName(startDate, id) + ".yaml"
}

func workoutsDir(userDir string) string {
	return filepath.Join(userDir, workoutsSubdir)
}

func workoutDir(userDir string, startDate time.Time, id string) string {
	return filepath.Join(workoutsDir(userDir), workoutBaseName(startDate, id))
}

func workoutFilePath(userDir string, startDate time.Time, id string) string {
	return filepath.Join(workoutDir(userDir, startDate, id), workoutFileName(startDate, id))
}

func (s *WorkoutsStore) Create(nickname string, workout *workouts.Workout) (*workouts.Workout, error) {
	workoutCommitMu.Lock()
	defer workoutCommitMu.Unlock()
	if err := s.checkExternalID(nickname, workout); err != nil {
		return nil, err
	}
	userDir := s.userDir(nickname)
	if err := os.MkdirAll(userDir, 0700); err != nil {
		return nil, fmt.Errorf("create user dir: %w", err)
	}
	wd := workoutsDir(userDir)
	if err := os.MkdirAll(wd, 0700); err != nil {
		return nil, fmt.Errorf("create workouts dir: %w", err)
	}

	id, err := s.allocateWorkoutID()
	if err != nil {
		return nil, err
	}
	workout.ID = id
	workout.Name = workouts.TrimWorkoutName(workout.Name)
	workout.Description = workouts.TrimWorkoutDescription(workout.Description)
	workout.Device = workouts.NormalizeDevice(workout.Device)

	var created *workouts.Workout
	err = s.withWorkoutChange(nickname, nil, workout, workout.SportType, func() error {
		created, err = s.saveNewWorkout(nickname, workout)
		return err
	})
	return created, err
}

func (s *WorkoutsStore) BeginCreate(nickname string, workout *workouts.Workout) (*workouts.Workout, string, func(), error) {
	userDir := s.userDir(nickname)
	if err := os.MkdirAll(userDir, 0700); err != nil {
		return nil, "", nil, fmt.Errorf("create user dir: %w", err)
	}
	wd := workoutsDir(userDir)
	if err := os.MkdirAll(wd, 0700); err != nil {
		return nil, "", nil, fmt.Errorf("create workouts dir: %w", err)
	}

	id, err := s.allocateWorkoutID()
	if err != nil {
		return nil, "", nil, err
	}
	workout.ID = id
	workout.Name = workouts.TrimWorkoutName(workout.Name)
	workout.Description = workouts.TrimWorkoutDescription(workout.Description)

	workoutDirPath := workoutDir(userDir, workout.StartDate, workout.ID)
	if _, err := os.Stat(workoutDirPath); err == nil {
		return nil, "", nil, workouts.ErrWorkoutExists
	}
	if err := os.Mkdir(workoutDirPath, 0700); err != nil {
		if os.IsExist(err) {
			return nil, "", nil, workouts.ErrWorkoutExists
		}
		return nil, "", nil, fmt.Errorf("create workout dir: %w", err)
	}

	cleanup := func() {
		_ = os.RemoveAll(workoutDirPath)
	}

	result := *workout
	dirName := filepath.Base(workoutDirPath)
	return &result, dirName, cleanup, nil
}

func (s *WorkoutsStore) WriteMetadata(nickname string, workout *workouts.Workout) error {
	return s.writeMetadata(nickname, workout, true)
}

func (s *WorkoutsStore) UpdateMetadata(nickname string, workout *workouts.Workout) error {
	return s.writeMetadata(nickname, workout, false)
}

func (s *WorkoutsStore) writeMetadata(nickname string, workout *workouts.Workout, allowCreate bool) error {
	workoutCommitMu.Lock()
	defer workoutCommitMu.Unlock()
	userDir := s.userDir(nickname)
	filePath := workoutFilePath(userDir, workout.StartDate, workout.ID)
	old, err := readWorkoutFromDir(filepath.Dir(filePath))
	if errors.Is(err, workouts.ErrWorkoutNotFound) {
		if !allowCreate {
			return workouts.ErrWorkoutNotFound
		}
		if err := s.checkExternalID(nickname, workout); err != nil {
			return err
		}
	} else if err != nil {
		return err
	}
	savedSport := ""
	if old == nil {
		savedSport = workout.SportType
	}
	return s.withWorkoutChange(nickname, old, workout, savedSport, func() error {
		return writeWorkoutYAML(filePath, workout)
	})
}

func (s *WorkoutsStore) Update(nickname string, workout *workouts.Workout) (*workouts.Workout, error) {
	workoutCommitMu.Lock()
	defer workoutCommitMu.Unlock()
	if workout == nil || workout.ID == "" {
		return nil, workouts.ErrInvalidWorkout
	}

	oldDir, err := s.findWorkoutDir(nickname, workout.ID)
	if err != nil {
		return nil, err
	}
	old, err := readWorkoutFromDir(oldDir)
	if err != nil {
		return nil, err
	}

	workout.Name = workouts.TrimWorkoutName(workout.Name)
	workout.Description = workouts.TrimWorkoutDescription(workout.Description)

	userDir := s.userDir(nickname)
	newDir := workoutDir(userDir, workout.StartDate, workout.ID)
	oldBase := filepath.Base(oldDir)
	newBase := filepath.Base(newDir)

	err = s.withWorkoutChange(nickname, old, workout, workout.SportType, func() error {
		if oldBase == newBase {
			return writeWorkoutYAML(filepath.Join(oldDir, oldBase+".yaml"), workout)
		}
		if _, err := os.Stat(newDir); err == nil {
			return workouts.ErrWorkoutExists
		}
		if err := os.Rename(oldDir, newDir); err != nil {
			return fmt.Errorf("rename workout dir: %w", err)
		}
		oldYAML := filepath.Join(newDir, oldBase+".yaml")
		newYAML := filepath.Join(newDir, newBase+".yaml")
		if err := os.Rename(oldYAML, newYAML); err != nil {
			// Best-effort rollback of directory rename.
			_ = os.Rename(newDir, oldDir)
			return fmt.Errorf("rename workout yaml: %w", err)
		}
		return writeWorkoutYAML(newYAML, workout)
	})
	if err != nil {
		return nil, err
	}
	result := *workout
	return &result, nil
}

func (s *WorkoutsStore) Get(nickname, workoutID string) (*workouts.Workout, error) {
	dir, err := s.findWorkoutDir(nickname, workoutID)
	if err != nil {
		return nil, err
	}
	return readWorkoutFromDir(dir)
}

func (s *WorkoutsStore) WorkoutDirName(nickname, workoutID string) (string, error) {
	dir, err := s.findWorkoutDir(nickname, workoutID)
	if err != nil {
		return "", err
	}
	return filepath.Base(dir), nil
}

func (s *WorkoutsStore) saveNewWorkout(nickname string, workout *workouts.Workout) (*workouts.Workout, error) {
	userDir := s.userDir(nickname)
	if err := os.MkdirAll(userDir, 0700); err != nil {
		return nil, fmt.Errorf("create user dir: %w", err)
	}
	wd := workoutsDir(userDir)
	if err := os.MkdirAll(wd, 0700); err != nil {
		return nil, fmt.Errorf("create workouts dir: %w", err)
	}

	exists, err := s.workoutIDExists(workout.ID)
	if err != nil {
		return nil, err
	}
	if exists {
		return nil, workouts.ErrWorkoutExists
	}

	workoutDirPath := workoutDir(userDir, workout.StartDate, workout.ID)
	if _, err := os.Stat(workoutDirPath); err == nil {
		return nil, workouts.ErrWorkoutExists
	}

	if err := os.Mkdir(workoutDirPath, 0700); err != nil {
		if os.IsExist(err) {
			return nil, workouts.ErrWorkoutExists
		}
		return nil, fmt.Errorf("create workout dir: %w", err)
	}

	filePath := workoutFilePath(userDir, workout.StartDate, workout.ID)
	if err := writeWorkoutYAML(filePath, workout); err != nil {
		_ = os.RemoveAll(workoutDirPath)
		return nil, err
	}

	result := *workout
	return &result, nil
}

func writeWorkoutYAML(filePath string, workout *workouts.Workout) error {
	data, err := yaml.Marshal(workout)
	if err != nil {
		return fmt.Errorf("marshal workout: %w", err)
	}

	tmp := filePath + ".tmp"
	if err := os.WriteFile(tmp, data, 0600); err != nil {
		return fmt.Errorf("write workout: %w", err)
	}
	if err := os.Rename(tmp, filePath); err != nil {
		return fmt.Errorf("rename workout: %w", err)
	}
	return nil
}

func readWorkoutFromDir(dir string) (*workouts.Workout, error) {
	dirName := filepath.Base(dir)
	filePath := filepath.Join(dir, dirName+".yaml")
	data, err := os.ReadFile(filePath)
	if err != nil {
		if os.IsNotExist(err) {
			return nil, workouts.ErrWorkoutNotFound
		}
		return nil, fmt.Errorf("read workout: %w", err)
	}

	var workout workouts.Workout
	if err := yaml.Unmarshal(data, &workout); err != nil {
		return nil, fmt.Errorf("parse workout: %w", err)
	}
	if workout.ID == "" {
		if idx := strings.Index(dirName, "Z-"); idx >= 0 && idx+2 < len(dirName) {
			workout.ID = dirName[idx+2:]
		}
	}
	return &workout, nil
}

func (s *WorkoutsStore) List(nickname string) ([]workouts.Workout, error) {
	return s.listAll(nickname)
}

func (s *WorkoutsStore) listAll(nickname string) ([]workouts.Workout, error) {
	wd := workoutsDir(s.userDir(nickname))
	entries, err := os.ReadDir(wd)
	if err != nil {
		if os.IsNotExist(err) {
			return nil, nil
		}
		return nil, fmt.Errorf("read workouts dir: %w", err)
	}

	result := make([]workouts.Workout, 0)
	for _, entry := range entries {
		if !entry.IsDir() {
			continue
		}
		workout, err := readWorkoutFromDir(filepath.Join(wd, entry.Name()))
		if errors.Is(err, workouts.ErrWorkoutNotFound) {
			continue
		}
		if err != nil {
			return nil, fmt.Errorf("read workout %q: %w", entry.Name(), err)
		}
		result = append(result, *workout)
	}

	sort.Slice(result, func(i, j int) bool {
		return workouts.FeedNewer(result[i].StartDate, result[i].ID, result[j].StartDate, result[j].ID)
	})
	return result, nil
}

func (s *WorkoutsStore) ListPage(nickname string, cursor *workouts.Cursor, limit int, sportTypes map[string]struct{}) ([]workouts.Workout, bool, error) {
	if limit <= 0 {
		limit = workouts.DefaultPageLimit
	}

	wd := workoutsDir(s.userDir(nickname))
	entries, err := os.ReadDir(wd)
	if err != nil {
		if os.IsNotExist(err) {
			return nil, false, nil
		}
		return nil, false, fmt.Errorf("read workouts dir: %w", err)
	}

	dirNames := make([]string, 0, len(entries))
	for _, entry := range entries {
		if entry.IsDir() {
			dirNames = append(dirNames, entry.Name())
		}
	}
	sort.Slice(dirNames, func(i, j int) bool {
		return dirNames[i] > dirNames[j]
	})

	var cursorKey string
	if cursor != nil {
		cursorKey = keys.WorkoutDirName(cursor.StartDate, "") + "\xff"
	}

	result := make([]workouts.Workout, 0, limit)
	var group []workouts.Workout
	var currentSecond time.Time
	for _, dirName := range dirNames {
		if cursorKey != "" && dirName >= cursorKey {
			continue
		}
		workout, err := readWorkoutFromDir(filepath.Join(wd, dirName))
		if errors.Is(err, workouts.ErrWorkoutNotFound) {
			continue
		}
		if err != nil {
			return nil, false, fmt.Errorf("read workout %q: %w", dirName, err)
		}
		second := workout.StartDate.Truncate(time.Second)
		if !second.Equal(currentSecond) {
			if workouts.AppendPageSecond(&result, group, cursor, limit, sportTypes) {
				return result, true, nil
			}
			group = group[:0]
			currentSecond = second
		}
		group = append(group, *workout)
	}
	hasMore := workouts.AppendPageSecond(&result, group, cursor, limit, sportTypes)
	return result, hasMore, nil
}

func (s *WorkoutsStore) RemoveEquipmentFromAll(nickname, equipmentID string) error {
	workoutCommitMu.Lock()
	defer workoutCommitMu.Unlock()

	wd := workoutsDir(s.userDir(nickname))
	entries, err := os.ReadDir(wd)
	if err != nil {
		if os.IsNotExist(err) {
			return nil
		}
		return fmt.Errorf("read workouts dir: %w", err)
	}

	for _, entry := range entries {
		if !entry.IsDir() {
			continue
		}

		dirName := entry.Name()
		dirPath := filepath.Join(wd, dirName)
		filePath := filepath.Join(dirPath, dirName+".yaml")
		data, err := os.ReadFile(filePath)
		if err != nil {
			return fmt.Errorf("read workout %q: %w", dirName, err)
		}

		var workout workouts.Workout
		if err := yaml.Unmarshal(data, &workout); err != nil {
			return fmt.Errorf("parse workout %q: %w", dirName, err)
		}

		changed := false
		filtered := make([]workouts.WorkoutEquipment, 0, len(workout.Equipment))
		for _, item := range workout.Equipment {
			if item.ID == equipmentID {
				changed = true
				continue
			}
			filtered = append(filtered, item)
		}
		if !changed {
			continue
		}

		workout.Equipment = filtered
		if err := writeWorkoutYAML(filePath, &workout); err != nil {
			return err
		}
	}

	return nil
}

func (s *WorkoutsStore) Delete(nickname, workoutID string) error {
	workoutCommitMu.Lock()
	defer workoutCommitMu.Unlock()
	dir, err := s.findWorkoutDir(nickname, workoutID)
	if err != nil {
		return err
	}
	remove := func() error {
		if err := os.RemoveAll(dir); err != nil {
			return fmt.Errorf("delete workout dir: %w", err)
		}
		return nil
	}
	old, err := readWorkoutFromDir(dir)
	if errors.Is(err, workouts.ErrWorkoutNotFound) {
		return remove()
	}
	if err != nil {
		// A damaged workout can still be deleted. Rebuild from what remains.
		return s.withWorkoutStats(nickname, false, "", func(*users.Profile) bool { return false }, remove)
	}
	return s.withWorkoutChange(nickname, old, nil, "", remove)
}

func (s *WorkoutsStore) DeleteAll(nickname string) ([]string, error) {
	workoutCommitMu.Lock()
	defer workoutCommitMu.Unlock()

	root := workoutsDir(s.userDir(nickname))
	entries, err := os.ReadDir(root)
	if os.IsNotExist(err) {
		return nil, nil
	}
	if err != nil {
		return nil, fmt.Errorf("read workouts dir: %w", err)
	}
	type savedWorkout struct {
		dir string
		id  string
	}
	var saved []savedWorkout
	for _, entry := range entries {
		if !entry.IsDir() {
			continue
		}
		dir := filepath.Join(root, entry.Name())
		workout, err := readWorkoutFromDir(dir)
		if errors.Is(err, workouts.ErrWorkoutNotFound) {
			// Imports can stage attachments before committing workout metadata.
			continue
		}
		if err != nil {
			return nil, fmt.Errorf("read workout %q: %w", entry.Name(), err)
		}
		saved = append(saved, savedWorkout{dir: dir, id: workout.ID})
	}

	deleted := make([]string, 0, len(saved))
	if len(saved) == 0 {
		return deleted, nil
	}
	err = s.withWorkoutStats(nickname, false, "", func(profile *users.Profile) bool {
		profile.RebuildWorkoutStats(nil)
		return true
	}, func() error {
		for _, workout := range saved {
			metadata := filepath.Base(workout.dir) + ".yaml"
			files, err := os.ReadDir(workout.dir)
			if err != nil {
				return fmt.Errorf("read workout directory: %w", err)
			}
			for _, file := range files {
				if file.Name() == metadata {
					continue
				}
				if err := os.RemoveAll(filepath.Join(workout.dir, file.Name())); err != nil {
					return fmt.Errorf("delete workout attachment: %w", err)
				}
			}
			// Keep the metadata available for a retry until attachment cleanup succeeds.
			if err := os.Remove(filepath.Join(workout.dir, metadata)); err != nil {
				return fmt.Errorf("delete workout metadata: %w", err)
			}
			deleted = append(deleted, workout.id)
			if err := os.Remove(workout.dir); err != nil {
				return fmt.Errorf("delete empty workout directory: %w", err)
			}
		}
		return nil
	})
	return deleted, err
}

func (s *WorkoutsStore) findWorkoutDir(nickname, workoutID string) (string, error) {
	wd := workoutsDir(s.userDir(nickname))
	entries, err := os.ReadDir(wd)
	if err != nil {
		if os.IsNotExist(err) {
			return "", workouts.ErrWorkoutNotFound
		}
		return "", err
	}

	suffix := "-" + workoutID
	for _, entry := range entries {
		if !entry.IsDir() {
			continue
		}
		if len(entry.Name()) > len(suffix) && entry.Name()[len(entry.Name())-len(suffix):] == suffix {
			return filepath.Join(wd, entry.Name()), nil
		}
	}
	return "", workouts.ErrWorkoutNotFound
}

func (s *WorkoutsStore) checkExternalID(nickname string, workout *workouts.Workout) error {
	if workout.ExternalID == nil {
		return nil
	}
	found, err := s.HasExternalID(nickname, workout.ExternalID.Name, workout.ExternalID.ID)
	if found {
		return workouts.ErrExternalIDExists
	}
	return err
}

func (s *WorkoutsStore) HasExternalID(nickname, name, id string) (bool, error) {
	name = strings.TrimSpace(name)
	id = strings.TrimSpace(id)
	if name == "" || id == "" {
		return false, nil
	}

	wd := workoutsDir(s.userDir(nickname))
	entries, err := os.ReadDir(wd)
	if err != nil {
		if os.IsNotExist(err) {
			return false, nil
		}
		return false, err
	}

	for _, entry := range entries {
		if !entry.IsDir() {
			continue
		}
		workout, err := readWorkoutFromDir(filepath.Join(wd, entry.Name()))
		if errors.Is(err, workouts.ErrWorkoutNotFound) {
			continue
		}
		if err != nil {
			return false, err
		}
		if workout.ExternalID == nil {
			continue
		}
		if strings.TrimSpace(workout.ExternalID.Name) == name && strings.TrimSpace(workout.ExternalID.ID) == id {
			return true, nil
		}
	}
	return false, nil
}

func newWorkoutID() (string, error) {
	b := make([]byte, workoutIDLength)
	alphabetSize := big.NewInt(int64(len(workoutIDAlphabet)))
	for i := range b {
		n, err := rand.Int(rand.Reader, alphabetSize)
		if err != nil {
			return "", fmt.Errorf("generate workout id: %w", err)
		}
		b[i] = workoutIDAlphabet[n.Int64()]
	}
	return string(b), nil
}

func (s *WorkoutsStore) workoutIDExists(id string) (bool, error) {
	usersRoot := filepath.Join(s.dataDir, data.UsersSubdir)
	users, err := os.ReadDir(usersRoot)
	if err != nil {
		if os.IsNotExist(err) {
			return false, nil
		}
		return false, err
	}

	suffix := "-" + id
	for _, userEntry := range users {
		if !userEntry.IsDir() {
			continue
		}
		entries, err := os.ReadDir(workoutsDir(filepath.Join(usersRoot, userEntry.Name())))
		if err != nil {
			if os.IsNotExist(err) {
				continue
			}
			return false, err
		}
		for _, entry := range entries {
			if entry.IsDir() && strings.HasSuffix(entry.Name(), suffix) {
				return true, nil
			}
		}
	}
	return false, nil
}

func (s *WorkoutsStore) allocateWorkoutID() (string, error) {
	const maxAttempts = 10
	for range maxAttempts {
		id, err := newWorkoutID()
		if err != nil {
			return "", err
		}
		exists, err := s.workoutIDExists(id)
		if err != nil {
			return "", fmt.Errorf("check workout id: %w", err)
		}
		if !exists {
			return id, nil
		}
	}
	return "", fmt.Errorf("failed to allocate unique workout id after %d attempts", maxAttempts)
}

// Import writes workout metadata as-is without allocating a new ID (migration).
func (s *WorkoutsStore) Import(nickname string, workout *workouts.Workout) error {
	if workout == nil || workout.ID == "" {
		return workouts.ErrInvalidWorkout
	}
	userDir := s.userDir(nickname)
	if err := os.MkdirAll(workoutsDir(userDir), 0700); err != nil {
		return fmt.Errorf("create workouts dir: %w", err)
	}
	workoutDirPath := workoutDir(userDir, workout.StartDate, workout.ID)
	if err := os.MkdirAll(workoutDirPath, 0700); err != nil {
		return fmt.Errorf("create workout dir: %w", err)
	}
	return writeWorkoutYAML(workoutFilePath(userDir, workout.StartDate, workout.ID), workout)
}

var _ workouts.Repository = (*WorkoutsStore)(nil)
