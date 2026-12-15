# maven deploy github action

[![License](https://img.shields.io/github/license/eitco/bom-maven-plugin.svg?style=for-the-badge)](https://opensource.org/license/mit)


This github action starts a maven build. It is a [composite action](https://docs.github.com/en/actions/creating-actions/creating-a-composite-action) 
that:

1. checks out the repository source code
    * using the [default checkout action](https://github.com/actions/checkout)
2. sets up a jdk and maven
    * using the [default setup-java action](https://github.com/actions/setup-java) 
3. executes maven
   1. `mvn deploy` if the `deploy` parameter is `true`, or is empty and the build was not triggered by dependabot
   2. otherwise `mvn install`

The action can be customized using the following parameters:

## java-version
The (major) version of the jdk.

default: **21**

## java-distribution
The jdk distribution

default: **temurin**

## gpg-private-key
The gpg private key to use for artifact signing. Make sure to use a github secret here. 

## gpg-key-name
The name of the gpg private key. Consider using a github secret here.

## gpg-passphrase
The passphrase of the gpg private key. Make sure to use a github secret here.

## deploy-user
The user to authenticate at the artifact repository. Consider using a github secret here.

## deploy-password
The password to authenticate at the artifact repository. Make sure to use a github secret here.

## deploy
Whether the artifacts are deployed (`true`) or only installed into the local repository (`false`). If empty, they are deployed, except for builds triggered by dependabot, which only install them because dependabot has no access to secrets. Any other value fails the action.

default: **empty** (deploy, or install for dependabot)

## Testing
The action is tested by its own workflow, `.github/workflows/test.yaml`. It runs the action against the sample project in `test/sample-project` with a throw-away gpg key, and checks the jdk, the installed and deployed artifacts, the signatures and the credentials maven received. The test needs no secrets, so it also runs for pull requests from forks and for dependabot.
