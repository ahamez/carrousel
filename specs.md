The following list describes the requirements of an Phoenix LiveView application that allows users to upload photos.

- The system shall ask users a 6 digits code to authorize them to upload photos
- The system shall use a unique 6 digits code for all users
- The system shall store the unique 6 digits score in the application configuration
- The system shall store photos on the local disk
- When a user connects to `/`, the system shall display a carrousel of all uploaded photos
- When a user connects to `/up`, the system shall display a screen with only one button that let the user upload one or more photos
- The carrousel of photos shall display photos in the order they were added
- When the carrousel has displayed all photos, the carousel shall start displaying all photos starting from the oldest one
- The carrousel shall provide an option to display photos in full screen
- When the carrousel is playing photos, pressing `P` shall pause the carousel
- When the carrousel is paused, pressing `P` shall starts the carousel
