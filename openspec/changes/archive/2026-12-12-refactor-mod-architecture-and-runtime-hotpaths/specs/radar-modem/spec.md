# Spec Delta

## REMOVED Requirements

### Requirement: Legacy radar tracking is excluded before ticking resumes
**Reason**: Pre-0.1.24 alpha radar-tracking save upgrade migration and its dedicated upgrade driver are retired; canonical 0.1.24 saves already enforce computer-rooted enrollment and dormant radar isolation.
**Migration**: Use a canonical 0.1.24 or fresh save. Unsupported pre-0.1.24 radar tracking records fail closed without silent data loss.
