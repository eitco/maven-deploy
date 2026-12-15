#!/usr/bin/env bash
# Asserts the result of one run of the action test. The environment is set by .github/workflows/test.yaml.
set -euo pipefail
: "${EXPECT_DEPLOY:?}" "${EXPECT_MAJOR:?}" "${EXPECT_VENDOR:?}" "${GROUP_PATH:?}" "${ARTIFACT:?}" "${VERSION:?}" "${GITHUB_WORKSPACE:?}"

project="${GITHUB_WORKSPACE}/test/sample-project"
installed="${HOME}/.m2/repository/${GROUP_PATH}/${ARTIFACT}/${VERSION}"
deployed="${project}/target/deploy-repo/${GROUP_PATH}/${ARTIFACT}/${VERSION}"
fail() { echo "::error::$*"; exit 1; }

# the jdk the action set up
props="$(java -XshowSettings:properties -version 2>&1)"
grep -Eq "^[[:space:]]+java\.specification\.version = ${EXPECT_MAJOR}\$" <<<"$props" \
  || fail "expected jdk ${EXPECT_MAJOR}"
grep -Eq "^[[:space:]]+java\.vendor = (${EXPECT_VENDOR})" <<<"$props" \
  || fail "expected a jdk vendor matching '${EXPECT_VENDOR}'"

# both paths install the artifacts into the local repository
for ext in jar pom; do
  [[ -s "${installed}/${ARTIFACT}-${VERSION}.${ext}" ]] || fail "${ext} was not installed"
done

if [[ "${EXPECT_DEPLOY}" != "true" ]]; then
  [[ ! -e "${project}/target/deploy-repo" ]] || fail "artifacts were deployed although deploying is disabled"
  if compgen -G "${project}/target/*.asc" >/dev/null; then
    fail "artifacts were signed although deploying is disabled"
  fi
  exit 0
fi

# deploy path: the action must have imported the key, and the artifacts must be signed and deployed
[[ "${GNUPGHOME:-}" == */setup-java-gpg-* ]] || fail "GNUPGHOME is not the isolated home of setup-java"
grep -Fq "${FPR:?}" <<<"$(gpg --batch --with-colons --list-secret-keys)" || fail "the generated key was not imported"
for ext in jar pom; do
  artifact_file="${deployed}/${ARTIFACT}-${VERSION}.${ext}"
  [[ -s "$artifact_file" && -s "${artifact_file}.asc" ]] || fail "${ext} or its signature was not deployed"
done

# the credentials must have reached maven
settings="${project}/target/effective-settings.xml"
grep -Fq "<username>${DEPLOY_USER:?}</username>" "$settings" || fail "deploy-user did not reach maven"
grep -Fq "<password>${DEPLOY_PASSWORD:?}</password>" "$settings" || fail "deploy-password did not reach maven"

# the signatures must verify with the public key alone
verify_home="$(mktemp -d /tmp/gnupg-verify.XXXXXX)"
trap 'GNUPGHOME="$verify_home" gpgconf --kill all >/dev/null 2>&1 || true; rm -rf "$verify_home"' EXIT
export GNUPGHOME="$verify_home"
gpg --batch --import <<<"${PUBLIC_KEY:?}"
for ext in jar pom; do
  artifact_file="${deployed}/${ARTIFACT}-${VERSION}.${ext}"
  gpg --batch --verify "${artifact_file}.asc" "$artifact_file"
done
