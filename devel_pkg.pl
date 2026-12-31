#!/usr/bin/env perl
use strict;
use Cwd qw(abs_path);
use File::Find;

print "\n***$ENV{GITHUB_INPUTS}***\n\n";

my $DEBUG = 0;
my $EXTRA_DOWNLOADS = 1;

(my $RECIPE = abs_path($0))=~s{/[^/]+$}{};
my $WORKING = "$RECIPE/.build/ios"; # where the script will build perl and then frameworks
my $DEVEL = "$RECIPE/.devel";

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
DEVEL:  $DEVEL
INFO

#
# collect the devel files
#

mkdir $DEVEL;
mkdir "$DEVEL/modules";
mkdir "$DEVEL/headers";
mkdir "$DEVEL/objects";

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
                  to $DEVEL/modules
STEP
		my @files = glob("$WORKING/$target/lib/*");
		for my $file (@files) {
			next if $file=~m{/auto$};
			run qq{cp -R '$file' "$DEVEL/modules/"};
		}
		my @files = glob("$WORKING/$target/lib/auto/*");

		# special processing for auto
		mkdir "$DEVEL/modules/auto";
		while (@files) {
			my $entry = shift @files;
			if (-d $entry) {
				push @files, glob("$entry/*");
				$entry=~s{$WORKING/$target/lib/}{$DEVEL/modules/};
debug "Making $entry\n";
				mkdir $entry;
				next;
			}

			# if we get here, we're a file
			# but we don't want the object files
			next if $entry=~/\.a$/;

			(my $newfile = $entry)=~s{$WORKING/$target/lib/}{$DEVEL/modules/};
			run qq{cp '$entry' "$newfile"};
		}

		#
		# all the .h files in the top-level, plus the two ios-sepcific headers
		#
	debug <<STEP;

Copying headers from $WORKING/$target
                 and $WORKING/deps
                  to $DEVEL//$target/headers
STEP
		my @files = (
			glob("$WORKING/$target/*.h"),
			glob("$WORKING/deps/*.h"),
		);
		for my $file (@files) {
			run qq{cp '$file' "$DEVEL/headers/"};
		}
	}

	#
	# libperl.a plus all the statically compiled extensions
	#
debug <<STEP;

Copying objects from $WORKING/$target
                 and $WORKING/$target/ext
                  to $DEVEL/objects/$target
STEP
	mkdir "$DEVEL/objects/$target";
	run qq{cp '$WORKING/$target/libperl.a' "$DEVEL/objects/$target/"};

	my @files = glob("$WORKING/$target/lib/auto/*");
	while (@files) {
		my $entry = shift @files;
		if (-d $entry) {
			push @files, glob("$entry/*");
			next;
		}

		# if we get here, we're a file
		# but we only want the object files
		next unless $entry=~/\.a$/;

		(my $newname = $entry)=~s{$WORKING/$target/lib/auto/}{};
		$newname=~s{/[^/]+$}{};
		$newname=~s{/}{-}g;
		run qq{cp '$entry' "$DEVEL/objects/$target/$newname.a"};
	}

	#my @ext = glob("$WORKING/$target/ext/*");
	#for my $ext (@ext) {
	#	my ($module) = $ext=~m{([^/]+)$};
	#	(my $path = $module)=~s{-}{/}g;
	#	my ($final) = $path=~m{([^/]+)$};
	#	run qq{cp "$WORKING/$target/lib/auto/$path/$final.a" "$DEVEL/objects/$target/$module.a"};
	#}
}

my $WORKING = "$RECIPE/.build/ios"; # where the script will build perl and then frameworks

if ($EXTRA_DOWNLOADS) {
	my $TARGET = "$RECIPE/.extra";
$DEBUG = 1;
	run qq{mv "$WORKING" "$TARGET"};
	my @frameworks = glob("$RECIPE/.build/*.xcframework");
	for my $file (@files) {
		run qq{mv "$file" "$TARGET/"};
	}
}
