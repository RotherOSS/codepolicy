#!/usr/bin/env perl
# --
# OTOBO is a web-based ticketing system for service organisations.
# --
# Copyright (C) 2001-2020 OTRS AG, https://otrs.com/
# Copyright (C) 2019-2026 Rother OSS GmbH, https://otobo.io/
# --
# This program is free software: you can redistribute it and/or modify it under
# the terms of the GNU General Public License as published by the Free Software
# Foundation, either version 3 of the License, or (at your option) any later version.
# This program is distributed in the hope that it will be useful, but WITHOUT
# ANY WARRANTY; without even the implied warranty of MERCHANTABILITY or FITNESS
# FOR A PARTICULAR PURPOSE. See the GNU General Public License for more details.
# You should have received a copy of the GNU General Public License
# along with this program. If not, see <https://www.gnu.org/licenses/>.
# --

use v5.24;
use strict;
use warnings;
use utf8;

# core modules
use Cwd;
use File::Spec;
use FindBin qw($RealBin);
use Getopt::Long qw(GetOptions);
use Pod::Usage qw(pod2usage);

# CPAN modules

# OTOBO modules

=head1 NAME

install-git-hooks.pl - install the OTOBO git hooks

=head1 SYNOPSIS

    install-git-hooks.pl [options]

Options:
    -h, --help                  show this help
    -d, --hooks-directory PATH  hooks directory to work on (default: ./.git/hooks)
    -f, --force                 overwrite existing hooks that are not symlinks

The hooks directory needs to be passed when setting up a worktree.
This is because F<.git> is a file in worktrees and thus F<.git/hooks> cant't be used.

    cd worktree_for_10_1
    git config extensions.worktreeConfig true
    mkdir .githooks
    git config --worktree core.hookspath .githooks
    ../CodePolicy_10_1/scripts/install-git-hooks.pl --hooks-directory .githooks

=head1 OPTIONS

=over 4

=item B<--hooks-directory> PATH

The hooks directory to install into. It is used exactly as given,
nothing is appended to it. Defaults to F<.git/hooks> below the current working directory.

=item B<--force>

Overwrite an existing hook even if it is a regular file. Without this option only
existing symlinks (e.g. from an earlier installation) are replaced.

=back

=head1 EXIT STATUS

0 on success, 1 if at least one hook could not be handled, 2 on invalid usage.

=cut

# Available hooks, in installation order: hook name => script in Kernel/TidyAll/git-hooks.
my @AvailableHooks = (
    [ 'pre-commit'         => 'pre-commit.pl' ],
    [ 'prepare-commit-msg' => 'prepare-commit-msg.pl' ],
);

# Parse command line options.
my %Options = (
    HooksDirectory => File::Spec->catdir( getcwd, '.git', 'hooks' ),
);

## no critic qw(OTOBO::ProhibitLowPrecedenceOps)
GetOptions(
    'help|h|?'            => \$Options{Help},
    'hooks-directory|d=s' => \$Options{HooksDirectory},
    'force|f'             => \$Options{Force},
    'quiet|q'             => \$Options{Quiet},
    'uninstall|u'         => \$Options{Uninstall},
    )
    or pod2usage(
        -exitval => 2,
        -verbose => 0
    );
pod2usage(
    '-exitval' => 0,
    -verbose   => 1
) if $Options{Help};
pod2usage(
    '-exitval => 2',
    -verbose => 0,
    -message => 'Unexpected arguments: ' . join( ' ', @ARGV )
) if @ARGV;

# The directory is used exactly as given, nothing is appended to it.
my $HooksDir = $Options{HooksDirectory};
die "Hooks directory '$HooksDir' not found. Run this from the top level of a git repository or use --hooks-directory.\n"
    unless -d $HooksDir;

my ( $NumDone, $NumSkipped, $NumFailed ) = ( 0, 0, 0 );

HOOK:
for my $Hook (@AvailableHooks) {
    my ( $Name, $Script ) = $Hook->@*;

    my $Target = File::Spec->catfile( $HooksDir, $Name );
    my $Exists = -e $Target || -l $Target;

    my $Source = File::Spec->catfile( $RealBin, '..', 'Kernel', 'TidyAll', 'git-hooks', $Script );
    if ( !-e $Source ) {
        warn "Hook script '$Source' not found, skipping '$Name'.\n";
        $NumFailed++;

        next HOOK;
    }

    # Replace existing symlinks (e.g. from an earlier installation), but protect
    # regular files, which may be custom hooks, unless --force was given.
    if ( $Exists && !-l $Target && !$Options{Force} ) {
        warn "Hook '$Name' exists and is not a symlink, skipping. Use --force to overwrite.\n";
        $NumSkipped++;

        next HOOK;
    }

    if ( $Exists && !unlink $Target ) {
        warn "Could not remove existing '$Target': $!\n";
        $NumFailed++;

        next HOOK;
    }

    if ( !symlink( $Source, $Target ) ) {
        warn "Could not create symlink '$Target': $!\n";
        $NumFailed++;

        next HOOK;
    }

    say "Installed hook '$Name'.";
    $NumDone++;
}

say "Installed $NumDone git hook(s) in $HooksDir ($NumSkipped skipped, $NumFailed failed).";

exit( $NumFailed ? 1 : 0 );
