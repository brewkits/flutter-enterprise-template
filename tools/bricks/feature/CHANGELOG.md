# 0.2.0

- Generates a whole package: pubspec, barrel, README and tests, in
  `feature_<name>/`.
- Every layer compiles and is wired: the data source goes through
  `BaseRemoteDataSource`, the repository through `executeApi`, and the route
  is added with `AppExtensions`.

# 0.1.0+1

- First version.
