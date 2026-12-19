# Module::Extract::Use

A Perl module that lists the modules a file uses. It parses the file with
PPI and never runs it. This file is in the repo but isn't distributed.

## Layout

* `lib/Module/Extract/Use.pm` is the whole module, including the small
  `Module::Extract::Use::Item` class for the results. `$VERSION` lives
  here.
* `examples/extract_modules` is a command-line program that uses the
  module. It's a modulino with its own `$VERSION`, and it isn't
  installed.
* `corpus/` has the files that the tests parse. They aren't meant to run,
  and the modules they name don't need to be installed.
* `Makefile.PL` is a modulino. Run it to build, or `require` it and call
  `arguments` to get the `WriteMakefile` data.
* `MANIFEST` lists the files in the distribution. Add new files to it.
* `Changes` is written at release time.
* The GitHub workflows come from https://github.com/briandfoy/github_workflows.

## Perl and prerequisites

* The minimum perl is v5.10.
* PPI is the only prerequisite outside core. The module loads it when it
  first parses a file.

## Tests

* `prove -lr t` runs the tests. So do `perl Makefile.PL` and `make test`.
* `t/test_manifest` (Test::Manifest) sets which tests `make test` runs,
  and in what order. Add new tests to it, including those in
  subdirectories, such as `rt/79273.t`.
* `xt/` has author tests.

## Behavior to preserve

* It doesn't die or warn for a bad file. It returns an empty list, and
  `error` has the reason.
* `get_modules_with_details` returns an array reference, and
  `get_modules` returns a list.
* Names from the import lists of `parent` and `base` are in the results
  with a false `direct`. `parent` and `base` are in there too.
* `no Foo` counts, because it loads `Foo`.
* `pragma` is PPI's guess, which is any all-lowercase name.
* It doesn't look inside string evals.
* Test::Prereq depends on `module` and `imports`.

## Settled decisions

* `use warnings;` followed by `no warnings;` in the module is deliberate.
* `Makefile.PL` overrides `ExtUtils::MM_Any::libscan` to stop the warning
  about `README.pod`. `INSTALL.SKIP` keeps that file from being installed.
