{ dashy-ui, yarn, nodejs_24, makeWrapper }:

# Dashy with its Node server.
#
# nixpkgs' dashy-ui is the static app only, with the config built in. The
# Node server is what reads conf.yml at each page load, saves the changes
# made in Dashy's editor, runs status checks, and checks a sign-in before it
# serves the config. This builds the same source and keeps the server and
# its production dependencies, the way Dashy's own image does.
dashy-ui.overrideAttrs (old: {
  pname = "dashy";

  nativeBuildInputs = old.nativeBuildInputs ++ [ yarn makeWrapper ];

  installPhase = ''
    runHook preInstall

    # The production dependencies only, from the same offline cache.
    yarn install --production --offline --frozen-lockfile --ignore-engines --ignore-scripts --no-progress

    app=$out/share/dashy
    mkdir -p $app/src/utils/config
    cp -R dist public services node_modules server.js package.json $app/
    cp src/utils/config/ConfigSchema.json $app/src/utils/config/
    cp user-data/conf.yml $app/example-conf.yml

    makeWrapper ${nodejs_24}/bin/node $out/bin/dashy \
      --add-flags $app/server.js \
      --set-default NODE_ENV production

    runHook postInstall
  '';

  meta = old.meta // { mainProgram = "dashy"; };
})
