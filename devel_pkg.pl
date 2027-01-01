#!/usr/bin/env perl
use strict;
use JSON::PP;
use Cwd qw(abs_path);
use File::Find;

# this one is for debugging what this file does
my $DEBUG = 0;

# this one is what we do if the workflow's debug paramter is true
my $EXTRA_DOWNLOADS = 0;

if ($ENV{GITHUB_INPUTS}) {
	my $inputs = eval { decode_json($ENV{GITHUB_INPUTS}) };
	if ($inputs->{debug}) {
		$EXTRA_DOWNLOADS = 1;
	}
}

(my $RECIPE = abs_path($0))=~s{/[^/]+$}{};
my $WORKING = "$RECIPE/.build/ios"; # where the script will build perl and then frameworks
my $MODULES = "$RECIPE/.modules";

#
# helper function
#

sub debug {
	return unless $DEBUG;

	print @_;
}

sub run {
	my ($cmd) = @_;

debug "Running: $cmd\n";

	system $cmd;
}

debug <<INFO;

RECIPE: $RECIPE
MODULES:  $MODULES
INFO

#
# collect the devel files
#

mkdir $MODULES;
mkdir "$MODULES";

#
# frameworks.sh has been altered to create an additional framework
# but package.sh has not yet been altered to create a new .xcframework
# file with headers and modulemap, so for now we're just grabbing the
# shared header files into a simple zip, for manual addition to compiler
# flags
# (we also grab perl's own library of .pm modules)
#

my $seen_common;
for my $target (qw(iphoneos-arm64 iphonesimulator-arm64 iphonesimulator-x86_64)) {
	# only get the modules and headers once
	unless ($seen_common) {
		$seen_common = 1;

		#
		# the entire lib folder to modules
		#
debug <<STEP;

Copying modules from $WORKING/$target/lib
                  to $MODULES
STEP
		my @files = glob("$WORKING/$target/lib/*");
		for my $file (@files) {
			next if $file=~m{/auto$};
			run qq{cp -R '$file' "$MODULES/"};
		}
		my @files = glob("$WORKING/$target/lib/auto/*");

		# special processing for auto
		mkdir "$MODULES/auto";
		while (@files) {
			my $entry = shift @files;
			if (-d $entry) {
				push @files, glob("$entry/*");
				$entry=~s{$WORKING/$target/lib/}{$MODULES/};
debug "Making $entry\n";
				mkdir $entry;
				next;
			}

			# if we get here, we're a file
			# but we don't want the object files
			next if $entry=~/\.a$/;

			(my $newfile = $entry)=~s{$WORKING/$target/lib/}{$MODULES/};
			run qq{cp '$entry' "$newfile"};
		}
	}
}

if ($EXTRA_DOWNLOADS) {
	my $TARGET = "$RECIPE/.extra";
	run qq{mv "$RECIPE/.build" "$TARGET"};
}
