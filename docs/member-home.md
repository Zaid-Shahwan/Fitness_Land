# Member Home

The Home tab reads the membership summary from the existing access response. It requests training and gym updates from `GET /auth/home` on entry and manual refresh. The endpoint verifies the Firebase token and requires an active member session. The server derives the member UID from that token.

The dashboard reads the following Firestore records. These paths define the contract for the workout and notification phases.

| Path | Dashboard fields |
| --- | --- |
| `users/{uid}/workoutDays/{YYYY-MM-DD}` | The date uses Asia/Amman. The document holds a workout `title` and integer `completedExercises` and `totalExercises` counts. |
| `users/{uid}/workoutSessions/{sessionId}` | The five most recent completed sessions supply their `title` and `completedAt` timestamp. |
| `publishedAnnouncements/{id}` | The endpoint checks the twenty most recent published records and returns up to three current headlines. Use `publishedAt`, optional `expiresAt`, and `title` or `titleAr`. Only place published member-facing notices in this collection. |

When a record is missing, the corresponding dashboard section displays its empty state. Backend failures display a retry action. The Workout and Progress shortcuts open the existing tabs. The workout and notification phases will supply the tools that write these records.
