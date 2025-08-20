# Software Requirements Specification

## 1. Functional Requirements

### 1.1 User Interface

- The system shall present only the controls and visual elements needed for each page’s primary task.
- The system interface shall be responsive.
- The system shall not display a header on any page.
- The system shall display flash messages for 10 seconds.
- The system shall not display a header, nor a footer, on any route, authenticated or unauthenticated.

### 1.2 Authentication

- While users are not authenticated, the system shall offer only one action: authenticate using a unique 6-digit code.
- When the system starts, the system shall read the 6-digit code from the environment variable `CARROUSEL_ACCESS_CODE`.

### 1.3 Routes

- While users are authenticated, when they connect to `/`, the system shall display a carrousel of all uploaded photos with an upload section below it that allows uploading only one photo at a time.
- While users are authenticated, when they connect to `/admin`, the system shall display an admin page
- While users are not authenticated, when they connect to any route, the system shall redirect them to the authentication page.

### 1.4 Photos Uploading

- When a photo is uploaded successfully, the system shall display a success flash message.
- If photo upload fails, then the system shall display a failure flash message with a descriptive error message.
- If photo upload fails, then the system shall log the specific reason.
- If a selected file has an invalid type, the system shall display a failure flash message that reads “File type not accepted”.
- The system shall store uploaded photos in the directory specified by the environment variable `CARROUSEL_PHOTOS_DIR`, defaulting to `./priv/static/photos` if not set.
- The system shall name each stored photo `<TIMESTAMP>-<SHA-1>.<EXT>` where:
  - `<TIMESTAMP>` is the upload date and time with millisecond resolution.
  - `<SHA-1>` is the SHA-1 sum of the photo.
  - `<EXT>` is the original file extension.
- When the system starts, if CARROUSEL_PHOTOS_DIR is not writable, the system shall log an error.
- When the system starts, if CARROUSEL_PHOTOS_DIR is not writable, the system shall display a banner on all pages indicating the issue.
- While a photo is being uploaded, the system shall display a progress indicator.
- While a photo is being uploaded, the system shall display a transient status toast that reads “Uploading...”, and clear it shortly before showing the success message to avoid visual flicker.
- When selected uploads reach 100% and there are no validation errors, the system shall automatically save the uploaded photo and it shall present to user the same carrousel page with a reset form.
- The system shall show only one button titled "Upload photo" that enables the user to select a photo and upload it at once.
- The system shall accept photos of size up to 32MB.
- The system shall allow the upload of only one photo at a time.
- If the user tries to upload more than 1 photo, then the system shall not authorize the upload and shall display a failure flash message with a descriptive error.
- When the system detects that a photo has already been uploaded, the system shall keep only the first instance and discard duplicates; it shall display an info-level flash including the existing filename and a link to view the existing photo.
- The system shall allow multiple users to upload a photo at the same time.
- On the carrousel page, an upload section appears below the carrousel showing only the upload button, centered.
- On the carrousel page's upload section, pressing Enter or Space while the "Upload photo" button is focused shall open the file picker; when a valid selection reaches 100% with no validation errors, pressing Enter shall submit/save the upload.
- When photos are added to `CARROUSEL_PHOTOS_DIR` directly via the filesystem (e.g. with `cp file.jpeg ./priv/static/photos`), the system shall automatically add these new photos to the carrousel and rename files accordingly to the `<TIMESTAMP>-<SHA-1>.<EXT>` specification.

### 1.5 Carousel

- The carrousel shall display photos in the order they were added.
- When the carrousel reaches the last photo, the system shall display the oldest photo next.
- While the carrousel is visible, when the user presses `F`, the system shall display photos in full-screen mode.
- While the carrousel is visible, when the user presses the right-arrow key, the system shall display the next photo.
- While the carrousel is visible, when the user presses the left-arrow key, the system shall display the previous photo.
- While the carrousel is playing photos, when the user presses `P`, the system shall pause playback.
- While the carrousel is paused, when the user presses `P`, the system shall resume playback.
- While the carrousel is paused, when the user presses `P`, the system shall show a small UI indicator that the carrousel is paused.
- While the carrousel is paused, the carrousel shall not advance automatically.
- While the carrousel is in full-screen mode, the background shall be black.
- While the carrousel is not in full-screen mode, the system shall display an overlay of available commands
- While the carrousel is in full-screen mode, the system shall not display the overlay of available commands

### 1.6 Administration panel

- The admin page shall:
  - show statistics:
    - numbers of photos
    - number of photos index entries
    - total size of used directory
  - show the path to the photo directory
  - show thumbnails of all photos in a vertical list (one item per row)
    - for each photo, it shall show its path, its SHA-1 hash, and its file size in human-readable units
    - the copy-to-clipboard button shall be placed before the value (to the left) for both Path and SHA-1
  - enable to trigger a reindex operation
  - support pagination of the list with Prev/Next and numbered page buttons; the page size shall be selectable among 10, 20, or 50 items (default: 10) and navigation shall clamp to valid page ranges
  - persist the current page size and page in the URL query parameters (e.g., `?size=20&page=2`); navigation and selection shall update the URL and respect bounds
  - provide copy-to-clipboard actions for each photo’s path and SHA-1 hash, with transient “Copied!” feedback

## 2. Non-Functional Requirements

- The system shall render interactive pages using Phoenix LiveView 1.1 ([link](https://github.com/phoenixframework/phoenix_live_view)).
- The system shall use the Tailwind framework for User Interface.
- The system shall use Elixir version 1.18.
- The system shall use Phoenix version 1.8.
- The system shall use the :file_system package to watch directories changes.
- The system shall undergo verification with unit tests.
- The system’s automated test suite shall achieve at least 75% code coverage.
- The system’s automated test suite shall use a temporary photos directory by setting a random `CARROUSEL_PHOTOS_DIR` for each unit, integration and E2E test.
- The system shall undergo property-based testing using StreamData ([link](https://github.com/whatyouhide/stream_data)).
- The system’s code shall always be compiled with `mix compile --warnings-as-errors`.
- The system’s source code shall always be formatted using `mix format`.
- The system’s source code shall pass static analysis using `mix credo` with no warnings in the default configuration.
- The system’s source code shall pass static analysis using `mix dialyzer` with no warnings in the default configuration.
- The system shall only use the local disk as storage location.
- The system shall provide end-to-end browser tests
- The system shall provide maintenance Mix tasks to manage the photo index: a task to rebuild the index (`mix carrousel.reindex`) and a task to report index orphans and unindexed files (`mix carrousel.clean_orphans`).
- When the system starts, it shall initialize an ETS storage with the SHA-1 of the photos present in `CARROUSEL_PHOTOS_DIR`.
- The system shall detect already-uploaded photos by comparing their SHA-1 with the SHA-1 stored in the ETS table.
- The system shall listen on the port defined by the environment variable `CARROUSEL_PORT` that defaults to `4000`.
- The system shall emit descriptive, structured logs (including event, reason, and counts) for upload validations, duplicate detections, and indexing outcomes.
- The system shall run on only one node (e.g. there's no need for node discovery)
