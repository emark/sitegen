use strict;
use warnings;

use Test::More;
use Cwd qw(getcwd);
use DBI;
use File::Spec;
use File::Temp qw(tempdir);
use Mojo::JSON qw(to_json);
use Mojo::UserAgent;

my $script = File::Spec->rel2abs('utils/extends/notify.pl');
die "Cannot read $script" unless -r $script;
my $cwd = getcwd;
chdir tempdir(CLEANUP => 1) or die $!;
local $ENV{HOME} = getcwd;
require local::lib;
local::lib->import('--quiet');
my $dsn = 'dbi:SQLite:dbname=bookings.db';
my $db = DBI->connect($dsn, '', '', {RaiseError => 1});
$db->do('CREATE TABLE calls (id INTEGER PRIMARY KEY, call TEXT, read INTEGER, notify INTEGER)');
my $data = to_json({map { $_ => 'test' } qw(guests_num option_of_living from_date
	from_time till_date till_time booking_comment)});
$db->do('INSERT INTO calls VALUES (1, ?, 0, 0), (2, ?, 1, 0)', undef, $data, $data);

my ($first, $second) = ('https://one.invalid', 'https://two.invalid');

sub notify {
	my ($tries, @responses) = @_;
	$db->do('UPDATE calls SET notify = 0');
	open my $config, '>', 'app.conf' or die $!;
	print $config "dsn#$dsn\ntable#calls\napi_gate#$first,$second\nrcpt#test\@example.org\ntoken#test\n";
	print $config "api_tries#$tries" if defined $tries;
	close $config;

	my @requests;
	no warnings qw(once redefine);
	local *Mojo::UserAgent::post = sub {
		my ($ua, $gate) = @_;
		push @requests, $gate;
		my $tx = $ua->build_tx(POST => $gate);
		my $status = shift @responses or die "Unexpected POST";
		if ($status eq 'offline' || $status eq 'disconnected'){
			$tx->connection('test') if $status eq 'disconnected';
			$tx->res->error({message => $status});
		}else{
			$tx->res->code($status)->message('Test response');
		}
		return $tx;
	};

	# Load the standalone script afresh with the current configuration.
	local (*GetCalls, *SendNotification);
	open my $output, '>', \my $log or die $!;
	local *STDOUT = $output;
	do $script;
	die $@ if $@;
	return [\@requests, $db->selectcol_arrayref('SELECT notify FROM calls ORDER BY id')];
}

for my $bad (0, -1, 'two', '') {
	eval { notify($bad) };
	like $@, qr/api_tries must be a positive integer/, "reject invalid attempt count '$bad'";
}

is_deeply notify(1, 503, 201), [[$first], [0, 0]], 'limit applies across all gates';
is_deeply notify(3, 503, 503, 201), [[$first, $second, $first], [1, 0]], 'cycle through gates until accepted';
is_deeply notify(3, 201), [[$first], [1, 0]], 'stop on HTTP 201 regardless of reason phrase';
is_deeply notify(undef, 503, 503), [[$first, $second], [0, 0]], 'default to one pass and keep failed calls pending';
is_deeply notify(2, 'offline', 201), [[$first, $second], [1, 0]], 'use the next gate if the connection fails';
is_deeply notify(2, 'disconnected'), [[$first], [0, 0]], 'do not immediately resend after an ambiguous disconnect';

$db->disconnect;
chdir $cwd or die $!;
done_testing();
