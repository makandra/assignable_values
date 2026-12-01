All notable changes to this project will be documented in this file.

This project adheres to [Semantic Versioning](http://semver.org/spec/v2.0.0.html).

## Unreleased

### Breaking changes

-

### Compatible changes

- Security fix: When the assignable values of a polymorphic `belongs_to` association are a scope, a record of another class with an id that exists in the scope is no longer accepted.
- Security fix: A `belongs_to` foreign key that points to a record the association cannot load (because it does not exist, or is hidden by a `default_scope` or by a scope on the association) is no longer accepted as blank. Newly assigned ids like these are now rejected, even with `allow_blank: true`. A saved reference stays valid as long as its foreign key is not changed, even if its record is now hidden or deleted.
- Validating a `belongs_to` association no longer loads the previously saved record, and no longer crashes when the foreign key of a polymorphic association changes.
- A saved record whose foreign key points to a record the association cannot load can no longer set that foreign key to blank, unless `allow_blank` is set.
- A polymorphic `belongs_to` with an id but a blank type is now rejected, even with `allow_blank: true`.
- When the assignable values are a scope over a subclass of the association's class (e.g. `Artist::AsSigned.where(...)` with ActiveType), a value of the association's class (a plain `Artist`) is no longer accepted. Use a scope over the association's own class instead (`Artist.where(...)`).
- A record now matches an allowed record with the same id when it is an instance of that record's class or of a subclass (e.g. from ActiveType). This works the same for an unloaded scope, a loaded scope and an Array of records. Before, an Array of records only accepted instances of exactly the same class.
- The decisions which `belongs_to` values are accepted are made in small private methods that you can override for unusual setups. See the README for the list.
- An unsaved record built through a `has_many` association that is used as assignable values (e.g. `user.artists.build`) is now accepted.
- Assignable values given as a model class (e.g. `{ Artist }`) no longer raise a `TypeError` when listing assignable values for a saved record whose association changed.
- Restricting a `belongs_to` association with a composite foreign key raises `AssignableValues::UnsupportedAssociation`. Such associations were never supported.
- The gemspec now requires ActiveRecord >= 7.0, matching the supported versions.

## 2.0.0 - 2025-12-18

### Breaking changes

- Drop support for Ruby < 3.1, Rails < 7.
- Removed legacy accessor methods `humanized_<value>s` (deprecated since 0.15.0). Use `humanized_assignable_<value>s` instead.
- Removed `humanized` method on string values returned by assignable_values.

## 1.1.1 - 2025-01-09

### Compatible changes

- Add Rails 8 support

## 1.1.0 - 2024-12-05

### Compatible changes

- Add complete support for attributes that are available through store accessors

## 1.0.1 - 2024-08-27

- Hook into railties correctly

## 1.0.0 - 2024-02-14

- This gem has been in productive use for 12 years now, time for a 1.0 release! 🥳

## 0.18.1 - 2023-09-06

### Compatible changes

- Calling `assignable_values_for` with unsupported options will raise an error.

## 0.18.0 - 2023-01-24

### Compatible changes

- Add support for Ruby 3.2

## 0.17.0 - 2022-07-27

### Compatible changes

- Allow to override humanization for inherited assignable_values

## 0.16.6 - 2022-03-16

### Breaking changes

- Remove no longer supported ruby versions (2.3.8, 2.4.2)
- Activate rubygems MFA

### Compatible changes

- test against ActiveRecord 7.0

## 0.16.5 - 2021-01-10

### Compatible changes

- Previously assigned values are no longer duplicated when calling the assignable_values method (fixes #32)

## 0.16.4 - 2020-10-15

### Compatible changes

- No longer crashes value blocks return `nil`.


## 0.16.3 - 2020-10-15

### Compatible changes

- No longer crashes when assigning `nil` to an attribute with assignable values that are provided as a scope.


## 0.16.2 - 2020-10-06

### Compatible changes

- when given a scope, do not load all records to memory during validation


## 0.16.1 - 2019-05-14

### Compatible changes

- add tests for Rails 6
- Humanized assignable value methods now also take the include_old_values option (fixes #25)


## 0.16.0 - 2019-02-20

### Breaking changes

- fix arity bug


## 0.15.1 - 2018-11-05

### Compatible changes

- Add `#humanized_values` for the `multiple: true` case.


## 0.15.0 - 2018-10-26

### Breaking changes

- `#humanized_values` is deprecated, in favour of `#humanized_assignablevalues`

### Compatible changes

- `#humanized_value(value)` and `#humanized_assignable_values` now also works for the `multiple: true` case


## 0.14.0 - 2018-09-17

### Compatible changes

- Add support for Array columns using `multiple: true`.


## 0.13.2 - 2018-01-23

### Compatible changes

- Get rid of deprecation warnings on Rails 5.1+.

Thanks to irmela.


## 0.13.1 - 2017-10-24

### Compatible changes

- Add Rails 5.1 compatibility.

Thanks to GuidoSchweizer.


## 0.13.0 - 2017-09-08

### Breaking changes

- No longer support providing humanized values as a hash in favour of always using I18n.

### Compatible changes

- Fix a bug with a `has_many :through` when return a nil object.

Thanks to foobear.


## Older releases

Please check commits.
