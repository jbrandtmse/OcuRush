# OcuRush on the contest image. The one RUN step installs everything at build time:
# it starts the instance, compiles OcuRush.Install.Installer, calls its Run, which
# loads the rest of the classes and the contest kit, and stops the instance. The
# build fails, with the installer's message, when Run returns an error. The page (web)
# and the state's shape file (tests/contract) are copied after that step, so a change
# to either does not run the install again.
# PROFILE: install profile (local, demo or test), set from OCURUSH_PROFILE.
# INSTALL_STAMP: a value that makes the install step run again when it changes.
FROM containers.intersystems.com/intersystems/supplychainorchestrator-community:2026.1-1.7.3

ARG PROFILE=local
ARG INSTALL_STAMP=

COPY --chown=irisowner:irisowner src /opt/ocurush/src
COPY --chown=irisowner:irisowner content /opt/ocurush/content

RUN echo "OcuRush install, profile ${PROFILE}, stamp '${INSTALL_STAMP}'" \
 && iris start IRIS quietly \
 && printf '%s\n' \
  'Set ok=0,sc=$SYSTEM.OBJ.Load("/opt/ocurush/src/OcuRush/Install/Installer.cls","ck-d")' \
  'If sc Set sc=0,sc=##class(OcuRush.Install.Installer).Run("/opt/ocurush/","'"${PROFILE}"'")' \
  'If sc Set ok=1' \
  'If ok Halt' \
  'Write "OcuRush install failed: ",$Select($Length(sc)>1:$SYSTEM.Status.GetOneStatusText(sc),1:"see the error above"),!' \
  'Do $SYSTEM.Process.Terminate($JOB,1)' \
  | iris session IRIS -U SC \
 && iris stop IRIS quietly

COPY --chown=irisowner:irisowner web /opt/ocurush/web
COPY --chown=irisowner:irisowner tests/contract /opt/ocurush/tests/contract
