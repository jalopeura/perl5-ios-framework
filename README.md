# perl5-ios-framework
Perl framework for iOS

This is based on holzschu's [perl5 framework](https://github.com/holzschu/perl5).

Key differences:
* An additional framework called perl5_embed is also built. (This one is for embedding into an app, rather than calling via ios_system.)
* Perl has been updated to version 5.44.0 and built with multiplicity. (Multiplicity in case you want to have more than one interpreter.)
* Three non-core extensions are included: Archive::Tar, DBI, DBD::SQLite
* Perl's module library is provided in a separate download.
