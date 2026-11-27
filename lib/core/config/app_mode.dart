/// How the app gets its data. Only sample data exists until the backend phase.
enum AppMode { sample, live }

const appMode = AppMode.sample;

bool get isSampleMode => appMode == AppMode.sample;
