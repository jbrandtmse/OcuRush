# OcuRush on the contest image. Two stages:
#  - source: copies src/ and, unless PROFILE is test, removes the folder the installer's TESTONLY names
#    (read from src/OcuRush/Install/Installer.cls), so that no layer of a local or demo image holds a test class;
#  - the image: the one RUN step installs everything at build time. It checks PROFILE against the installer's PROFILES, starts the instance,
#    compiles OcuRush.Install.Installer, calls its Run with the image flag, which loads the rest of the classes and the contest kit and,
#    as its last step, seals the service user's password so that the image holds none that signs in, and stops the instance. The build fails, with
#    the installer's message, when Run returns an error. The page (web) and the state's shape file (tests/contract) are copied after that step, so a change
#    to either does not run the install again.
# PROFILE: install profile (local, demo or test), set from OCURUSH_PROFILE.
# INSTALL_STAMP: a value that makes the install step run again when it changes.
FROM containers.intersystems.com/intersystems/supplychainorchestrator-community:2026.1-1.7.3 AS source

ARG PROFILE=local

COPY --chown=irisowner:irisowner src /opt/ocurush/src
RUN TESTONLY=$(sed -n 's/^Parameter TESTONLY = "\([^"]*\)";.*/\1/p' /opt/ocurush/src/OcuRush/Install/Installer.cls) \
 && [ -n "${TESTONLY}" ] \
 && if [ "${PROFILE}" != test ]; then rm -rf "/opt/ocurush/src/OcuRush/${TESTONLY}"; fi

FROM containers.intersystems.com/intersystems/supplychainorchestrator-community:2026.1-1.7.3

ARG PROFILE=local
ARG INSTALL_STAMP=

COPY --from=source --chown=irisowner:irisowner /opt/ocurush/src /opt/ocurush/src
COPY --chown=irisowner:irisowner content /opt/ocurush/content

RUN PROFILES=$(sed -n 's/^Parameter PROFILES = "\([^"]*\)";.*/\1/p' /opt/ocurush/src/OcuRush/Install/Installer.cls) \
 && case ",${PROFILES}," in *",${PROFILE},"*) ;; *) \
      echo "OcuRush install: PROFILE must be $(printf '%s' "${PROFILES}" | sed -e 's/,/, /g' -e 's/\(.*\), /\1 or /'), not '${PROFILE}'." >&2; exit 1;; esac \
 && echo "OcuRush install, profile ${PROFILE}, stamp '${INSTALL_STAMP}'" \
 && iris start IRIS quietly \
 && printf '%s\n' \
  'Set ok=0,sc=$SYSTEM.OBJ.Load("/opt/ocurush/src/OcuRush/Install/Installer.cls","ck-d")' \
  'If sc Set sc=0,sc=##class(OcuRush.Install.Installer).Run("/opt/ocurush/","'"${PROFILE}"'",0,1)' \
  'If sc Set ok=1' \
  'If ok Halt' \
  'Write "OcuRush install failed: ",$Select($Length(sc)>1:$SYSTEM.Status.GetOneStatusText(sc),1:"see the error above"),!' \
  'Do $SYSTEM.Process.Terminate($JOB,1)' \
  | iris session IRIS -U SC \
 && iris stop IRIS quietly

COPY --chown=irisowner:irisowner web /opt/ocurush/web
COPY --chown=irisowner:irisowner tests/contract /opt/ocurush/tests/contract
