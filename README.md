# Git Resource

Tracks commits, tags, or branches in a [git](http://git-scm.com/) repository.

<a href="https://ci.concourse-ci.org/teams/main/pipelines/resource/jobs/build?vars.type=%22git%22">
  <img src="https://ci.concourse-ci.org/api/v1/teams/main/pipelines/resource/jobs/build/badge?vars.type=%22git%22" alt="Build Status">
</a>


## Source Configuration

<table>
  <tr>
    <th>Field Name</th>
    <th>Description</th>
  </tr>
  <tr>
    <td><code>version_type</code> (Optional)</td>
    <td>
        <ul>
            <li><code>commits</code> (Default): Resource will return commits from the specified branch. Can also be used to find tags on a branch.</li>
            <li><code>tags</code>: Resource will find matching tags from the git repo.</li>
            <li><code>branches</code>: Resource will return a list of branches from the git repo.</li>
        </ul>
    </td>
  </tr>
</table>

The following fields are used by all `version_type`'s.
<table>
  <tr>
    <th>Field Name</th>
    <th>Description</th>
  </tr>
  <tr>
    <td><code>uri</code> (Required)</td>
    <td>The location of the repository.</td>
  </tr>
  <tr>
    <td><code>private_key</code> (Optional)</td>
    <td>Private key to use when using an <code>ssh@</code> format <code>uri</code>. Example:
      <pre>
private_key: |
  -----BEGIN RSA PRIVATE KEY-----
  ...
  -----END RSA PRIVATE KEY-----
      </pre>
    </td>
  </tr>
  <tr>
    <td><code>private_key_user</code> (Optional)</td>
    <td>Enables setting User in the ssh config.</td>
  </tr>
  <tr>
    <td><code>private_key_passphrase</code> (Optional)</td>
    <td>To unlock <code>private_key</code> if it is protected by a passphrase.</td>
  </tr>
  <tr>
    <td><code>forward_agent</code> (Optional)</td>
    <td>Enables ForwardAgent SSH option when set to true. Useful when using proxy/jump hosts. Defaults to false.</td>
  </tr>
  <tr>
    <td><code>username</code> (Optional)</td>
    <td>Username for HTTP(S) auth when pulling/pushing. This is needed when only HTTP/HTTPS protocol for git is available (which does not support private key auth) and auth is required.</td>
  </tr>
  <tr>
    <td><code>github_app_id</code> (Optional)</td>
    <td>GitHub App ID (or Client ID) to use to authenticate as.</td>
  </tr>
  <tr>
    <td><code>github_app_private_key</code> (Optional)</td>
    <td>GitHub App private key credential for generating access tokens.</td>
  </tr>
  <tr>
    <td><code>github_app_org</code> (Optional)</td>
    <td>Organization where GitHub App is installed.</td>
  </tr>
  <tr>
    <td><code>github_app_user</code> (Optional)</td>
    <td>User or owner of the repository where GitHub App is installed. If <code>github_app_repo</code> is not present, GitHub app is assumed to be installed on the user, otherwise it is assumed to be installed in the repository.</td>
  </tr>
  <tr>
    <td><code>github_app_repo</code> (Optional)</td>
    <td>Repository where GitHub App is installed. <code>github_app_user</code> must also be set.</td>
  </tr>
  <tr>
    <td><code>github_api_url</code> (Optional)</td>
    <td>GitHub REST API base URL for GitHub App authentication. Defaults to <code>https://api.github.com</code> for GitHub.com, <code>https://api.HOST</code> for Enterprise Cloud hosts ending in <code>.ghe.com</code>, and <code>https://HOST/api/v3</code> for other hosts (Enterprise Server). Non-default ports are preserved; HTTPS port <code>443</code> is normalized away. An explicit HTTPS URL overrides detection; trailing slashes are removed. Embedded credentials, query strings, and fragments are not supported.</td>
  </tr>
  <tr>
    <td><code>github_api_version</code> (Optional)</td>
    <td>REST API version sent in the <code>X-GitHub-Api-Version</code> header for GitHub App requests. Defaults to <code>2022-11-28</code>. Specify a string in <code>YYYY-MM-DD</code> format supported by the target GitHub instance.</td>
  </tr>
  <tr>
    <td><code>password</code> (Optional)</td>
    <td>Password for HTTP(S) auth when pulling/pushing.</td>
  </tr>
  <tr>
    <td><code>credential_hosts</code> (Optional)</td>
    <td>List of hostnames the HTTP(S) <code>username</code>/<code>password</code> may be sent to. When set, the credentials are written to <code>.netrc</code> scoped to these hosts instead of the <code>default</code> entry, which matches every host. Hosts are specified with no protocol, e.g. <code>github.com</code>. Submodules on hosts not listed here will not receive these credentials; use <code>submodule_credentials</code> for those. When omitted, credentials match all hosts (previous behavior).</td>
  </tr>
  <tr>
    <td><code>skip_ssl_verification</code> (Optional)</td>
    <td>Skips git ssl verification by exporting <code>GIT_SSL_NO_VERIFY=true</code>.</td>
  </tr>
  <tr>
    <td><code>submodule_credentials</code> (Optional)</td>
    <td>List of credentials for HTTP(S), GitHub App, or SSH auth when pulling git submodules, including repositories on the same host that need a different App installation or credential.
      <ul>
        <li>http(s) credentials:
          <ul>
            <li><code>host</code> : The host to connect to. Note that <code>host</code> is specified with no protocol extensions.</li>
            <li><code>username</code> : Username for HTTP(S) auth when pulling submodule.</li>
            <li><code>password</code> : Password for HTTP(S) auth when pulling submodule.</li>
            <li><code>url</code> : Alternatively, a full HTTPS repository URL instead of <code>host</code> to scope the credentials to one repository. Use this for PAT credentials on a host also using GitHub App authentication.</li>
          </ul>
        </li>
        <li>GitHub App credentials:
          <ul>
            <li><code>url</code> : Full HTTPS repository URL, including for nested submodules. For a relative submodule URL, configure the absolute URL that Git resolves it to.</li>
            <li><code>github_app_id</code>, <code>github_app_private_key</code> : App ID and PEM private key.</li>
            <li><code>github_app_org</code> or <code>github_app_user</code>, with optional <code>github_app_repo</code> : Select the installation as for the main source.</li>
            <li><code>github_api_url</code> : Optional API base URL; detected independently from the entry's URL, not inherited from the main source.</li>
            <li><code>github_api_version</code> : Optional API version; inherits the main source's version, or defaults to <code>2022-11-28</code>.</li>
          </ul>
        </li>
        <li>ssh credentials:
          <ul>
            <li><code>url</code> : Submodule url, as specified in the <code>.gitmodule</code> file. Support full or relative ssh url.</li>
            <li><code>private_key</code> : Private key for SSH auth when pulling submodule.</li>
            <li><code>private_key_passphrase</code> : <em>Optional.</em> To unlock <code>private_key</code> if it is protected by a passphrase.</li>
          </ul>
        </li>
        <li>example:
          <pre>
submodule_credentials:
  # http(s) credentials
- host: github.com
  username: git-user
  password: git-password
  # GitHub App for a different repository/installation on the same host
- url: https://github.com/other-org/product.git
  github_app_id: ((product-app.id))
  github_app_private_key: ((product-app.private-key))
  github_app_org: other-org
  # repository-specific PAT on a host that also uses an App
- url: https://github.com/legacy-org/product.git
  username: git-user
  password: ((legacy-product.pat))
  # ssh credentials
- url: git@github.com:org-name/repo-name.git
  private_key: |
    -----BEGIN RSA PRIVATE KEY-----
    ...
    -----END RSA PRIVATE KEY-----
  private_key_passphrase: ssh-passphrase # (optional)
  # ssh credentials with relative url
- url: ../org-name/repo-name.git
  private_key: |
    -----BEGIN RSA PRIVATE KEY-----
    ...
    -----END RSA PRIVATE KEY-----
  private_key_passphrase: ssh-passphrase # (optional)
          </pre>
        </li>
      </ul>
    </td>
  </tr>
  <tr>
    <td><code>git_config</code> (Optional)</td>
    <td>
        Specified as a list of pairs <code>name</code> and <code>value</code>. It will configure git global options, setting each name with each value.
        <p>This can be useful to set options like <code>credential.helper</code> or similar.</p>
        <p>See the <a href="https://git-scm.com/docs/git-config"><code>git-config(1)</code> manual page</a> for more information and documentation of existing git options.</p>
        <p>Example:
        <pre>
git_config:
  - name: push.recurseSubmodules
    value: "no"
        </pre>
        </p>
    </td>
  </tr>
  <tr>
    <td><code>disable_ci_skip</code> (Optional)</td>
    <td>Allows for commits that have been labeled with <code>[ci skip]</code> or <code>[skip ci]</code> previously to be discovered by the resource.</td>
  </tr>
  <tr>
    <td><code>commit_verification_keys</code> (Optional)</td>
    <td>Array of GPG public keys that the resource will check against to verify the commit (details below).</td>
  </tr>
  <tr>
    <td><code>commit_verification_key_ids</code> (Optional)</td>
    <td>
        Array of GPG public key ids that the resource will check against to
        verify the commit (details below). The corresponding keys will be
        fetched from the key server specified in <code>gpg_keyserver</code>. The
        ids can be short id, long id or fingerprint.
    </td>
  </tr>
  <tr>
    <td><code>gpg_keyserver</code> (Optional)</td>
    <td>GPG keyserver to download the public keys from. Defaults to <code>hkp://keyserver.ubuntu.com/</code>.</td>
  </tr>
  <tr>
    <td><code>git_crypt_key</code> (Optional)</td>
    <td>
        Base64 encoded <a href="https://github.com/AGWA/git-crypt">git-crypt</a>
        key. Setting this will unlock / decrypt the repository with
        <code>git-crypt</code>. To get the key simply execute <code>git-crypt
        export-key -- - | base64</code> in an encrypted repository.
    </td>
  </tr>
  <tr>
    <td><code>https_tunnel</code> (Optional)</td>
    <td>Information about an HTTPS proxy that will be used to tunnel SSH-based git commands over. Has the following sub-properties:
      <ul>
        <li><code>proxy_host</code>: <em>Required.</em> The host name or IP of the proxy server</li>
        <li><code>proxy_port</code>: <em>Required.</em> The proxy server's listening port</li>
        <li><code>proxy_user</code>: <em>Optional.</em> If the proxy requires authentication, use this username</li>
        <li><code>proxy_password</code>: <em>Optional.</em> If the proxy requires authenticate, use this password</li>
      </ul>
    </td>
  </tr>
  <tr>
    <td><code>debug</code> (Optional)</td>
    <td>
        Set to <code>true</code> to enable. Sets the following for check/get/put
        steps of the resource. Secrets may not be correctly redacted due the
        JSON encoding of longer secret strings.
        <pre>
set -x
export GIT_TRACE=1
export GIT_TRACE_PACKFILE=1
export GIT_CURL_VERBOSE=1
        </pre>
    </td>
  </tr>
</table>

The following fields are used exclusively by `version_type: commits`.
<table>
  <tr>
    <th>Field Name</th>
    <th>Description</th>
  </tr>
  <tr>
    <td><code>branch</code> (Optional)</td>
    <td>
        The branch to track. This is optional if the resource is only used in
        <code>get</code> steps; however, it is required when used in a
        <code>put</code> step. If unset, <code>get</code> steps will checkout
        the repository's default branch; usually <code>master</code> but <a
        href="https://help.github.com/articles/setting-the-default-branch/">could
        be different</a>.
    </td>
  </tr>
  <tr>
    <td><code>paths</code> (Optional)</td>
    <td>
        If specified (as a list of glob patterns), only changes to the specified files will yield new versions from <code>check</code>.
        Example:
        <pre>
- name: repo
  type: git
  source:
    paths:
      - some-folder/*
      - another/folder/path/*
        </pre>
    </td>
  </tr>
  <tr>
    <td><code>sparse_paths</code> (Optional)</td>
    <td>
        If specified (as a list of glob patterns), only these paths will be
        checked out. Should be used with <code>paths</code> to only trigger on
        desired paths. <code>paths</code> and <code>sparse_paths</code> may be
        the same or you can configure <code>sparse_paths</code> to check out
        other paths.
        Example:
        <pre>
- name: repo
  type: git
  source:
    paths:
      - some-folder/*
      - another/folder/path/*
    sparse_paths:
      - some-folder/*
      - another/folder/path/*
        </pre>
    </td>
  </tr>
  <tr>
    <td><code>ignore_paths</code> (Optional)</td>
    <td>
        The inverse of <code>paths</code>; changes to the specified files are
        ignored. <p>Note that if you want to push commits that change these
        files via a <code>put</code>, the commit will still be "detected", as <a
        href="https://github.com/concourse/concourse/issues/534"><code>check</code>
        and <code>put</code> both introduce versions</a>. To avoid this you
        should define a second resource that you use for commits that change
        files that you don't want to feed back into your pipeline - think of one
        as read-only (with <code>ignore_paths</code>) and one as write-only
        (which shouldn't need it).</p>
        Example:
        <pre>
- name: repo
  type: git
  source:
    ignore_paths:
      - some-folder/*
      - another/folder/path/*
        </pre>
    </td>
  </tr>
  <tr>
    <td><code>tag_filter</code> (Optional)</td>
    <td>
        If specified, the resource will only detect commits that have a tag
        matching the expression that have been made against the
        <code>branch</code>. Patterns are <a
        href="http://man7.org/linux/man-pages/man7/glob.7.html">glob(7)</a>
        compatible (as in, bash compatible).
    </td>
  </tr>
  <tr>
    <td><code>tag_regex</code> (Optional)</td>
    <td>
        If specified, the resource will only detect commits that have a tag
        matching the expression that have been made against the
        <code>branch</code>. Patterns are <a
        href="https://www.gnu.org/software/grep/manual/grep.html">grep</a>
        compatible (extended matching enabled, matches entire lines only).
        Ignored if <code>tag_filter</code> is also specified.
    </td>
  </tr>
  <tr>
    <td><code>tag_behaviour</code> (Optional)</td>
    <td>
        If <code>match_tagged</code> (the default), then the resource will only
        detect commits that are tagged with a tag matching
        <code>tag_regex</code> and <code>tag_filter</code>, and match all other
        filters. If <code>match_tag_ancestors</code>, then the resource will
        only detect commits matching all other filters and that are ancestors of
        a commit that are tagged with a tag matching <code>tag_regex</code> and
        <code>tag_filter</code>.
    </td>
  </tr>
  <tr>
    <td><code>fetch_tags</code> (Optional)</td>
    <td>If <code>true</code> the flag <code>--tags</code> will be used to fetch all tags in the repository. If <code>false</code> no tags will be fetched.</td>
  </tr>
  <tr>
    <td><code>commit_filter</code> (Optional)</td>
    <td>Object containing commit message filters
      <ul>
        <li><code>exclude</code>: <em>Optional.</em> Array containing strings that should cause a commit to be skipped</li>
        <li><code>exclude_all_match</code>: <em>Optional.</em> Boolean wheater it should match all the exclude filters "AND", default: false</li>
        <li><code>include</code>: <em>Optional.</em> Array containing strings that <em>MUST</em> be included in commit messages for the commit to not be skipped</li>
        <li><code>include_all_match</code>: <em>Optional.</em> Boolean wheater it should match all the include filters "AND", default: false</li>
      </ul>
      <p><strong>Note</strong>: <em>You must escape any regex sensitive characters, since the string is used as a regex filter.</em> For example, using <code>[skip deploy]</code> or <code>[deploy skip]</code> to skip non-deployment related commits in a deployment pipeline:</p>
      <pre>
commit_filter:
  exclude: ["\\[skip deploy\\]", "\\[deploy skip\\]"]
      </pre>
    </td>
  </tr>
  <tr>
    <td><code>version_depth</code> (Optional)</td>
    <td>The number of versions to return when performing a check</td>
  </tr>
  <tr>
    <td><code>search_remote_refs</code> (Optional)</td>
    <td>
        True to search remote refs for the input version when checking out
        during the get step. This can be useful during the <code>get</code> step
        after a <code>put</code> step for unconventional workflows. One example
        workflow is the <code>refs/for/&lt;branch&gt;</code> workflow used by
        gerrit which 'magically' creates a <code>refs/changes/nnn</code>
        reference instead of the straight forward
        <code>refs/for/&lt;branch&gt;</code> reference that a git remote would
        usually create. See also <code>out params.refs_prefix</code>.
    </td>
  </tr>
</table>

The following fields are used exclusively by `version_type: tags`.
<table>
  <tr>
    <th>Field Name</th>
    <th>Description</th>
  </tr>
  <tr>
    <td><code>tag_filters</code> (Optional)</td>
    <td>
        A list of glob patterns used to filter tags. Only matching tags will be
        returned. Patterns are <a href="http://man7.org/linux/man-pages/man7/glob.7.html">glob(7)</a>
        compatible (as in, bash compatible). If you're only specifying one glob
        pattern you can use <code>tag_filter</code>.
    </td>
  </tr>
  <tr>
    <td><code>tag_regex</code> (Optional)</td>
    <td>
        Regex pattern used to filter tags. Only matching tags will be returned.
        Patterns are <a href="https://www.gnu.org/software/grep/manual/grep.html">grep</a>
        compatible (extended matching enabled).
        Ignored if <code>tag_filter(s)</code> is also specified.
        Examples:
        <ul>
        <li><code>^v[0-9]+\.[0-9]+\.[0-9]+$</code> - Matches tags like <code>v1.2.3</code> and won't match tags that include metadata or labels</li>
        <li><code>^v2\.[0-9]+\.[0-9]+$</code> - Matches tags starting with <code>v2</code></li>
        <ul>
    </td>
  </tr>
  <tr>
    <td><code>tag_sort</code> (Optional)</td>
    <td> Sorting is applied after filtering. Accepts the following values:
        <ul>
            <li><code>creatordate</code> (Default): Uses git's built-in sorting by the creation date of the tag</li>
            <li><code>version</code>: Uses <code>sort -V</code> to sort all matching tags.</li>
        </ul>
    </td>
  </tr>
</table>

The following fields are used exclusively by `version_type: branches`.
<table>
  <tr>
    <th>Field Name</th>
    <th>Description</th>
  </tr>
  <tr>
    <td><code>branch_filters</code> (Optional)</td>
    <td>
        A list of glob patterns used to filter branches. Only matching branches will be returned.
        Patterns are <a href="http://man7.org/linux/man-pages/man7/glob.7.html">glob(7)</a>
        compatible (as in, bash compatible).
    </td>
  </tr>
  <tr>
    <td><code>branch_regex</code> (Optional)</td>
    <td>
        Regex pattern used to filter branches. Only matching branches will be returned.
        Patterns are <a href="https://www.gnu.org/software/grep/manual/grep.html">grep</a>
        compatible (extended matching enabled).
        Ignored if <code>branch_filters</code> is also specified.
    </td>
  </tr>
</table>

### Example

Resource configuration for a private repo with an HTTPS proxy:

``` yaml
resources:
- name: source-code
  type: git
  source:
    uri: git@github.com:concourse/git-resource.git
    branch: master
    private_key: |
      -----BEGIN RSA PRIVATE KEY-----
      ...
      -----END RSA PRIVATE KEY-----
    git_config:
    - name: core.bigFileThreshold
      value: 10m
    disable_ci_skip: true
    git_crypt_key: AEdJVEN...snip...AAA==
    https_tunnel:
      proxy_host: proxy-server.mycorp.com
      proxy_port: 3128
      proxy_user: myuser
      proxy_password: myverysecurepassword
```

Resource configuration for a private repo with a private submodule from different git server:

``` yaml
resources:
- name: source-code
  type: git
  source:
    uri: git@github.com:concourse/git-resource.git
    branch: master
    submodule_credentials:
    - host: some.other.git.server
      username: user
      password: verysecurepassword
    private_key: |
      -----BEGIN RSA PRIVATE KEY-----
      ...
      -----END RSA PRIVATE KEY-----
```

Fetching a repo with only 100 commits of history:

``` yaml
- get: source-code
  params: {depth: 100}
```

Pushing local commits to the repo:

``` yaml
- get: some-other-repo
- put: source-code
  params: {repository: some-other-repo}
```

Fetching a repo pinned to a specific commit:

``` yaml
resources:
- name: source-code
  type: git
  source:
    uri: git@github.com:concourse/git-resource.git
    branch: master
  version:
    ref: commit-sha
```

Resource configuration for a repo authenticated by a GitHub App:

``` yaml
resources:
- name: source-code
  type: git
  source:
    uri: https://github.com/concourse/git-resource
    branch: master
    github_app_id: mPL4Ecjs4FqYC9PKcGny
    github_app_org: concourse
    github_app_private_key: |
      -----BEGIN RSA PRIVATE KEY-----
      ...
      -----END RSA PRIVATE KEY-----
```

### GitHub App authentication on GitHub Enterprise

Register and install the App on the target GitHub instance, granting access to
the repository. Contents read permission is needed for `check` and `get`;
Contents write permission is needed for `put`, subject to repository rules.
Use an HTTPS repository URI with a DNS hostname or IPv4 address, optionally with
a port. Embedded credentials, query strings, and fragments are not supported.

For Enterprise Server, the API endpoint is automatically derived from the
repository URI. You can also set it explicitly:

```yaml
resources:
- name: source-code
  type: git
  source:
    uri: https://github.example.com/my-org/my-repo.git
    branch: main
    github_app_id: ((github-app.id))
    github_app_org: my-org
    github_app_private_key: ((github-app.private-key))
    github_api_url: https://github.example.com/api/v3
    github_api_version: "2022-11-28"
```

The API URL receives the App JWT, so only configure a trusted endpoint. Git
credentials remain scoped to the repository host, even if the API host differs.
If an internal CA is required, provide a trusted CA bundle to both curl
(`CURL_CA_BUNDLE`) and Git (`GIT_SSL_CAINFO`) in the resource container. The
`skip_ssl_verification` setting affects Git only, not the API requests.

Do not enable `debug: true` when using App credentials: shell tracing can expose
private keys and tokens. Each resource invocation generates an installation
token; tokens are not refreshed within a long-running invocation.

If any `github_app_*` setting has a nonempty value, the main source must provide
the complete App configuration. Missing App ID, PEM key, or organization/user
selection fails the operation rather than falling back to PAT credentials. When
all App settings are absent, empty, or null, existing PAT/SSH authentication is
unchanged. Submodule App entries always require complete configuration.

The API version defaults to `2022-11-28`; set `github_api_version` if your instance
requires another supported version. GitHub Enterprise Server release versions and
REST API versions are different: check the instance's supported API versions.

Failed API requests stop the resource operation and report the curl exit code and
HTTP status without logging response bodies or raw curl diagnostics. For HTTP
`000`, check container DNS, VPN/proxy connectivity, and CA trust (curl exit `60`
indicates certificate verification failure). For `401`, check the App ID, private
key, and system clock; for `403`/`404`, check installation access and permissions.
An unsupported or retired API version may return `400` or `410`. Redirects are not
followed; configure the final API endpoint directly.

See [manual Enterprise App testing](docs/github-app-enterprise-testing.md) for
build commands, a private-repository check/get/put smoke test, and Concourse
validation steps. The existing SSH/proxy integration suite does not test App
authentication.

#### Submodules using other Apps

The main source's App token remains available to HTTPS repositories on its host.
Submodules covered by that installation do not need another App entry, provided
the installation grants access to every required repository. For a different App
or installation, configure a repository-specific entry:

```yaml
source:
  uri: https://github.example.com/landscape-org/landscape.git
  github_app_id: ((landscape-app.id))
  github_app_private_key: ((landscape-app.private-key))
  github_app_org: landscape-org
  submodule_credentials:
  - url: https://github.example.com/product-org/product.git
    github_app_id: ((product-app.id))
    github_app_private_key: ((product-app.private-key))
    github_app_org: product-org
```

Each App entry obtains its own installation token before Git operations. Its
credential helper matches the HTTPS host and repository path, overriding the
main host-wide helper for that repository only. URLs with and without a final
`.git` suffix are treated as the same repository. Declare nested repositories too
if they require separate credentials. These helpers apply to commit and tag gets
and recursive submodule fetches; URL-specific App entries are not SSH keys.

An entry must choose App, username/password, or SSH credentials, not mix methods.
Incomplete App entries, duplicate repository URLs, and entries overriding the
main repository URL fail instead of silently using another credential. Failure
to generate a submodule token stops the resource operation. Existing host-based
PAT and SSH entries remain supported; when mixing PATs and Apps on one host, use
HTTPS `url` entries for PATs too so the main App helper cannot take precedence.

Tokens are regenerated for each check/get/put invocation, not refreshed during
a single long-running operation. Repository-specific helpers from a previous
invocation are cleared before applying the current submodule configuration.
The resource also clears its previous main App helper when the main source's
App configuration is removed, so reused containers can switch back to PAT auth.
Cleanup tolerates already-missing Git settings but fails on unexpected Git
configuration errors, retaining its tracking file so cleanup can be retried.

To validate on Enterprise Server, use private parent, child, and nested scratch
repositories with separate App installations. Run a recursive get without PATs,
confirm all pinned commits are checked out, then repeat with a URL-specific PAT
for one child. Verify that denying a child App access fails; a successful main
repository clone alone does not validate submodule authentication. Do not enable
debug logging or use production credentials during this test.

## Behavior

The behavior of the resource changes based on the specified `version_type`.
Expand the relevant section to learn more about how the `check/get/put` steps
work for each `version_type`.

<details>
    <summary><code>version_type: commits</code></summary>

### `check`: Check for new commits

The repository is cloned (or pulled if already present), and any commits
from the given version on are returned. If no version is given, the ref
for `HEAD` is returned.

Any commits that contain the string `[ci skip]` will be ignored. This
allows you to commit to your repository without triggering a new version.

### `get`: Clone the repository, at the given ref

Clones the repository to the destination, and locks it down to a given ref.
It will return the same given ref as version.

`git-crypt` encrypted repositories will automatically be decrypted, when the
correct key is provided set in `source.git_crypt_key`.

#### `get` Parameters

<table>
  <tr>
    <th>Field Name</th>
    <th>Description</th>
  </tr>
  <tr>
    <td><code>depth</code><br/><i>Optional</i></td>
    <td>
        If a positive integer is given, <i>shallow</i> clone the repository
        using the <code>--depth</code> option. To prevent newer commits that do
        not pass a <code>paths</code> filter test from skewing the cloned
        history away from <code>version.ref</code>, this resource will
        automatically deepen the clone until <code>version.ref</code> is found
        again. It will deepen with exponentially increasing steps until a
        maximum of 127 + <code>depth</code> commits or else resort to unshallow
        the repository.
    </td>
  </tr>
<tr>
    <td><code>fetch</code><br/><i>Optional</i></td>
    <td>
        Additional branches to fetch and make available in the cloned repository.
        This is useful when you need to perform operations like rebasing or
        merging with branches other than the one being checked out.
        <br/><br/>
        Specify as a list of branch names. Each branch will be fetched from
        origin and made available as a local branch.
        <br/><br/>
        <strong>Example:</strong> Fetching additional branches for rebasing
        <pre>
- get: source-code
  params:
    fetch:
      - develop
      - main
      - feature/experimental
        </pre>
        After the <code>get</code> step completes, you can perform operations
        like:
        <pre>
- task: rebase-on-main
  config:
    platform: linux
    inputs:
      - name: source-code
    run:
      path: sh
      args:
        - -exc
        - |
          cd source-code
          git rebase main
        </pre>
    </td>
  </tr>
  <tr>
    <td><code>fetch_tags</code><br/><i>Optional</i></td>
    <td>
      If <code>true</code> the flag <code>--tags</code> will be used to fetch all tags in the repository. If <code>false</code> no tags will be fetched.
      <br/><br/>
      Will override <code>fetch_tags</code> source configuration if defined.
    </td>
  </tr>
  <tr>
    <td><code>submodules</code><br/><i>Optional</i></td>
    <td>
        If <code>none</code>, submodules will not be fetched. If specified as a
        list of paths, only the given paths will be fetched. If not specified,
        or if <code>all</code> is explicitly specified, all submodules are
        fetched.
    </td>
  </tr>
  <tr>
    <td><code>submodule_recursive</code><br/><i>Optional</i></td>
    <td>If <code>false</code>, a flat submodules checkout is performed. If not specified, or if <code>true</code> is explicitly specified, a recursive checkout is performed.</td>
  </tr>
  <tr>
    <td><code>submodule_remote</code><br/><i>Optional</i></td>
    <td>
        If <code>true</code>, the submodules are checked out for the specified
        remote branch specified in the <code>.gitmodules</code> file of the
        repository. If not specified, or if <code>false</code> is explicitly
        specified, the tracked sub-module revision of the repository is used to
        check out the submodules.
    </td>
  </tr>
  <tr>
    <td><code>disable_git_lfs</code><br/><i>Optional</i></td>
    <td>If <code>true</code>, will not fetch Git LFS files.</td>
  </tr>
  <tr>
    <td><code>clean_tags</code><br/><i>Optional</i></td>
    <td>
        If <code>true</code> all incoming tags will be deleted. This is useful
        if you want to push tags, but have reasonable doubts that the tags
        cached with the resource are outdated. The default value is
        <code>false</code>.
    </td>
  </tr>
  <tr>
    <td><code>short_ref_format</code><br/><i>Optional</i></td>
    <td>When populating <code>.git/short_ref</code> use this <code>printf</code> format. Defaults to <code>%s</code>.</td>
  </tr>
  <tr>
    <td><code>timestamp_format</code><br/><i>Optional</i></td>
    <td>
        When populating <code>.git/commit_timestamp</code> use this options to
        pass to <a
        href="https://git-scm.com/docs/git-log#Documentation/git-log.txt---dateltformatgt"><code>git
        log --date</code></a>. Defaults to <code>iso8601</code>.
    </td>
  </tr>
  <tr>
    <td><code>describe_ref_options</code><br/><i>Optional</i></td>
    <td>
        When populating <code>.git/describe_ref</code> use this options to call
        <a href="https://git-scm.com/docs/git-describe"><code>git
        describe</code></a>. Defaults to <code>--always --dirty --broken</code>.
    </td>
  </tr>
  <tr>
    <td><code>all_branches</code><br/><i>Optional</i></td>
    <td>
        If <code>true</code> the flag <code>--single-branch</code> will be
        excluded and all branches will be fetched from the repository. If
        <code>false</code> or not specified, only a single branch (either
        <code>source.branch</code> or the default branch) will be fetched.
    </td>
  </tr>
  <tr>
    <td><code>debug</code> (Optional)</td>
    <td>
        Set to <code>true</code> to enable. Sets the following for check/get/put
        steps of the resource. Secrets may not be correctly redacted due the
        JSON encoding of longer secret strings.
        <pre>
set -x
export GIT_TRACE=1
export GIT_TRACE_PACKFILE=1
export GIT_CURL_VERBOSE=1
        </pre>
    </td>
  </tr>
</table>

#### GPG signature verification

If `commit_verification_keys` or `commit_verification_key_ids` is specified in
the source configuration, it will additionally verify that the resulting commit
has been GPG signed by one of the specified keys. It will error if this is not
the case.

#### Additional files populated

* `.git/ref`: Version reference detected and checked out. It will usually contain the commit SHA-1 ref, but also the
  detected tag name when using `tag_filter` or `tag_regex`.

* `.git/commit`: Full SHA-1 commit hash.

* `.git/short_ref`: Short (first seven characters) of the `.git/ref`. Can be templated with `short_ref_format`
  parameter.

* `.git/branch`: Name of the original branch that was cloned.

* `.git/tags`: Comma-separated list of tags associated with this commit.

* `.git/author`: Commit author name.

* `.git/author_date`: Timestamp when the author originally created the commit.

* `.git/committer`: For committer notification on failed builds. This special file `.git/committer` which is populated
  with the email address of the author of the last commit. This can be used
  together with a resource to send notifications in an `on_failure` step.

* `.git/committer_name`: Name of the commit author.

* `.git/committer_date`: Timestamp when the commit was added to the repository.

* `.git/commit_message`: For publishing the Git commit message on successful builds.

* `.git/commit_timestamp`: For tagging builds with a timestamp.

* `.git/describe_ref`: Version reference detected and checked out. Can be templated with `describe_ref_options`
  parameter. By default, it will contain the
  `<latest annoted git tag>-<the number of commit since the tag>-g<short_ref>` (eg. `v1.6.2-1-g13dfd7b`). If the repo
  was never tagged before, this falls back to a short commit SHA-1 ref.

* `.git/url`: Web URL to view the commit (if applicable).

* `.git/metadata.json`: Complete metadata object in JSON format containing all metadata fields.

### `put`: Push to a repository

Push the checked-out reference to the source's URI and branch. All tags are
also pushed to the source. If a fast-forward for the branch is not possible
and the `rebase` parameter is not provided, the push will fail.

#### Parameters

<table>
  <tr>
    <th>Field Name</th>
    <th>Description</th>
  </tr>
  <tr>
    <td><code>repository</code><br/><i>Required</i></td>
    <td>The path of the repository to push to the source.</td>
  </tr>
  <tr>
    <td><code>rebase</code><br/><i>Optional</i></td>
    <td>If pushing fails with non-fast-forward, continuously attempt rebasing and pushing.</td>
  </tr>
  <tr>
    <td><code>rebase_strategy</code><br/><i>Optional</i></td>
    <td>Merge strategy to use during rebase (e.g., <code>recursive</code>, <code>ort</code>, <code>octopus</code>, <code>ours</code>, <code>subtree</code>). Passed via <code>--strategy</code> flag.</td>
  </tr>
  <tr>
    <td><code>rebase_strategy_option</code><br/><i>Optional</i></td>
    <td>Strategy-specific options passed via <code>-X</code> flag. Can be a string (space-separated) or array of options (e.g., <code>theirs</code>, <code>ours</code>, <code>ignore-space-change</code>).</td>
  </tr>
  <tr>
    <td><code>merge</code><br/><i>Optional</i></td>
    <td>If pushing fails with non-fast-forward, continuously attempt to merge remote to local before pushing. Only one of <code>merge</code> or <code>rebase</code> can be provided, but not both.</td>
  </tr>
  <tr>
    <td><code>returning</code><br/><i>Optional</i></td>
    <td>
        When passing the <code>merge</code> flag, specify whether the merge
        commit or the original, unmerged commit should be passed as the output
        ref. Options are <code>merged</code> and <code>unmerged</code>. Defaults
        to <code>merged</code>.
    </td>
  </tr>
  <tr>
    <td><code>tag</code><br/><i>Optional</i></td>
    <td>If this is set then HEAD will be tagged. The value should be a path to a file containing the name of the tag.</td>
  </tr>
  <tr>
    <td><code>only_tag</code><br/><i>Optional</i></td>
    <td>When set to 'true' push only the tags of a repo.</td>
  </tr>
  <tr>
    <td><code>tag_prefix</code><br/><i>Optional</i></td>
    <td>If specified, the tag read from the file will be prepended with this string. This is useful for adding <code>v</code> in front of version numbers.</td>
  </tr>
  <tr>
    <td><code>force</code><br/><i>Optional</i></td>
    <td>When set to 'true' this will force the branch to be pushed regardless of the upstream state.</td>
  </tr>
  <tr>
    <td><code>annotate</code><br/><i>Optional</i></td>
    <td>
        If specified the tag will be an <a
        href="https://git-scm.com/book/en/v2/Git-Basics-Tagging#Annotated-Tags">annotated</a>
        tag rather than a <a
        href="https://git-scm.com/book/en/v2/Git-Basics-Tagging#Lightweight-Tags">lightweight</a>
        tag. The value should be a path to a file containing the annotation
        message.
    </td>
  </tr>
  <tr>
    <td><code>notes</code><br/><i>Optional</i></td>
    <td>If this is set then notes will be added to HEAD to the <code>refs/notes/commits</code> ref. The value should be a path to a file containing the notes.</td>
  </tr>
  <tr>
    <td><code>branch</code><br/><i>Optional</i></td>
    <td>
      The branch to push commits.
      <br/><br/>
      Note that the version produced by the <code>put</code> step will be picked
      up by subsequent <code>get</code> steps even if the <code>branch</code>
      differs from the <code>branch</code> specified in the source. To avoid
      this, you should use two resources of read-only and write-only.
    </td>
  </tr>
  <tr>
    <td><code>refs_prefix</code><br/><i>Optional</i></td>
    <td>
      Allows pushing to refs other than heads. Defaults to <code>refs/heads</code>.
      <br/><br/>
      Useful when paired with <code>source.search_remote_refs</code> in cases where the git remote renames the ref you pushed.
    </td>
  </tr>
  <tr>
    <td><code>push_options</code> (Optional)</td>
    <td>
        An array of strings that will be passed as <a
        href="https://git-scm.com/docs/git-push#Documentation/git-push.txt--ooption"><code>--push-option</code></a>
        flags when pushing to the repository. Example:
        <pre>
- push-option-1
- push-option-2
        </pre>
    </td>
  </tr>
  <tr>
    <td><code>debug</code> (Optional)</td>
    <td>
        Set to <code>true</code> to enable. Sets the following for check/get/put
        steps of the resource. Secrets may not be correctly redacted due the
        JSON encoding of longer secret strings.
        <pre>
set -x
export GIT_TRACE=1
export GIT_TRACE_PACKFILE=1
export GIT_CURL_VERBOSE=1
        </pre>
    </td>
  </tr>
</table>

</details>

<details>
    <summary><code>version_type: tags</code></summary>

### `check`: Check for new tags

Checks for new tags, filtering by `tag_filters` or `tag_regex` if specified.
Each version emitted will be the tag and the ref it points to.

### `get`: Clone the repository at the given tag

Shallow clones the repository to the destination, checking out the given
tag in a detached HEAD state.

`git-crypt` encrypted repositories will automatically be decrypted, when the
correct key is provided set in `source.git_crypt_key`.

#### `get` Parameters

<table>
  <tr>
    <th>Field Name</th>
    <th>Description</th>
  </tr>
  <tr>
    <td><code>submodules</code><br/><i>Optional</i></td>
    <td>
        If <code>none</code>, submodules will not be fetched. If specified as a
        list of paths, only the given paths will be fetched. If not specified,
        or if <code>all</code> is explicitly specified, all submodules are
        fetched.
    </td>
  </tr>
  <tr>
    <td><code>submodule_recursive</code><br/><i>Optional</i></td>
    <td>If <code>false</code>, a flat submodules checkout is performed. If not specified, or if <code>true</code> is explicitly specified, a recursive checkout is performed.</td>
  </tr>
  <tr>
    <td><code>submodule_remote</code><br/><i>Optional</i></td>
    <td>
        If <code>true</code>, the submodules are checked out for the specified
        remote branch specified in the <code>.gitmodules</code> file of the
        repository. If not specified, or if <code>false</code> is explicitly
        specified, the tracked sub-module revision of the repository is used to
        check out the submodules.
    </td>
  </tr>
  <tr>
    <td><code>disable_git_lfs</code><br/><i>Optional</i></td>
    <td>If <code>true</code>, will not fetch Git LFS files.</td>
  </tr>
  <tr>
    <td><code>short_ref_format</code><br/><i>Optional</i></td>
    <td>When populating <code>.git/short_ref</code> use this <code>printf</code> format. Defaults to <code>%s</code>.</td>
  </tr>
  <tr>
    <td><code>timestamp_format</code><br/><i>Optional</i></td>
    <td>
        When populating <code>.git/commit_timestamp</code> use this options to
        pass to <a
        href="https://git-scm.com/docs/git-log#Documentation/git-log.txt---dateltformatgt"><code>git
        log --date</code></a>. Defaults to <code>iso8601</code>.
    </td>
  </tr>
  <tr>
    <td><code>debug</code> (Optional)</td>
    <td>
        Set to <code>true</code> to enable. Sets the following for check/get/put
        steps of the resource. Secrets may not be correctly redacted due the
        JSON encoding of longer secret strings.
        <pre>
set -x
export GIT_TRACE=1
export GIT_TRACE_PACKFILE=1
export GIT_CURL_VERBOSE=1
        </pre>
    </td>
  </tr>
</table>

#### GPG signature verification

If `commit_verification_keys` or `commit_verification_key_ids` is specified in
the source configuration, it will additionally verify that the resulting commit
has been GPG signed by one of the specified keys. It will error if this is not
the case.

#### Additional files populated

* `.git/tag`: Tag detected and checked out.

* `.git/ref`: Full SHA-1 commit hash.

* `.git/short_ref`: Short (first seven characters) of the `.git/ref`. Can be templated with `short_ref_format`
  parameter.

* `.git/author`: Commit author name.

* `.git/author_date`: Timestamp when the author originally created the commit.

* `.git/committer`: For committer notification on failed builds. This special file `.git/committer` which is populated
  with the email address of the author of the last commit. This can be used
  together with a resource to send notifications in an `on_failure` step.

* `.git/committer_name`: Name of the commit author.

* `.git/committer_date`: Timestamp when the commit was added to the repository.

* `.git/commit_message`: For publishing the Git commit message on successful builds.

* `.git/commit_timestamp`: For tagging builds with a timestamp.

* `.git/url`: Web URL to view the commit (if applicable).

* `.git/metadata.json`: Complete metadata object in JSON format containing all metadata fields.

### `put`: No-op

There is no implementation for this step. It will error if you try to use it. If
you want to push new tags, use `version_type: commits`.

</details>

<details>
    <summary><code>version_type: branches</code></summary>

### `check`: Check for new branches

The list of remote branches are enumerated, filtered by `branch_filters` or
`branch_regex` if specified, and compared to the existing set of branches. If
any branches are new or removed, a new version is emitted. Branches are sorted
lexicographically using `sort` before comparing.

If no branches are found a special `NONE` version is emitted.

### `get`: List the given branches

Produces a `branches.json` file containing a JSON array of the branches from the
given version. Example of the contents of the file:
```json
[
  "feature/add-button",
  "feature/refactor-model",
  "fix/ui-bug"
]
```

### `put`: No-op

There is no implementation for this step. It will error if you try to use it.

</details>

## Development

### Prerequisites

* golang is *required* - version 1.9.x is tested; earlier versions may also
  work.
* docker is *required* - version 17.06.x is tested; earlier versions may also
  work.

### Running the tests

The tests have been embedded with the `Dockerfile`; ensuring that the testing
environment is consistent across any `docker` enabled platform. When the docker
image builds, the test are run inside the docker container, on failure they
will stop the build.

Run the tests with the following command:

```sh
docker build -t git-resource --target tests .
```

The normal suite includes a local GitHub App integration fixture for real HTTPS
recursive clones with multiple installations and mixed PAT/App credentials. It
needs no external GitHub credentials or repositories. The Docker test stage
installs `openssh-keygen`, Python (the HTTPS fixture server), and
`git-daemon` (Git's HTTP backend). These dependencies are not added to the
production resource image.

#### Note about the integration tests

If you want to run the integration tests, a bit more work is required. You will require
an actual git repo to which you can push and pull, configured for SSH access. To do this,
add two files to `integration-tests/ssh` (note that names **are** important):

* `test_key`: This is the private key used to authenticate against your repo.
* `test_repo`: This file contains one line of the form `test_repo_url[#test_branch]`.
  If the branch is not specified, it defaults to `master`. For example,
  `git@github.com:concourse-git-tester/git-resource-integration-tests.git` or
  `git@github.com:concourse-git-tester/git-resource-integration-tests.git#testing`

### Contributing

Please make all pull requests to the `master` branch and ensure tests pass
locally.
