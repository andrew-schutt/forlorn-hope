import { defineConfig, loadEnv, searchForWorkspaceRoot } from "vite";
import elmPlugin from "vite-plugin-elm";

export default defineConfig(({ mode }) => {
  // VITE_RASTRO_DIR, an absolute path set in the environment, names a
  // rastro checkout for main.js to load rastro-elm from, on the dev server
  // only. The dev server serves only this project's files unless told
  // otherwise, so that checkout is allowed too. Unset, nothing changes.
  const rastroDir = loadEnv(mode, process.cwd(), "VITE_").VITE_RASTRO_DIR;
  return {
    plugins: [elmPlugin()],
    ...(rastroDir
      ? { server: { fs: { allow: [searchForWorkspaceRoot(process.cwd()), rastroDir] } } }
      : {}),
  };
});
