use strict;
use warnings;

use Cwd qw(getcwd);
use DBI;
use File::Copy qw(copy);
use File::Temp qw(tempdir);
use FindBin;
use Test::More;

my $cwd = getcwd;
my $root = tempdir(CLEANUP => 1);
mkdir "$root/utils" or die $!;
copy("$FindBin::Bin/../utils/setconf.sh", "$root/utils/setconf.sh") or die $!;
chdir "$root/utils" or die $!;

is(system('bash', 'setconf.sh'), 0, 'initialize a fresh checkout');
chdir $root or die $!;
my $config = do './sitegen.conf';
ok($config, 'configuration loads from the project root') or BAIL_OUT($@ || $!);
ok(exists $config->{api_token}, 'booking API setting is present');
ok(-d $config->{downloads}, 'downloads directory exists');
ok(-f $config->{log_upd}, 'dashboard can read the update log');

open my $schema, '<', 'db/schema.sql' or die $!;
my $db = DBI->connect($config->{dsn}, '', '', {RaiseError => 1});
while (my $sql = <$schema>) {
	$db->do($sql);
}
close $schema;

my $pages = $config->{prefix} . $config->{sitename};
$db->do("INSERT INTO $pages (url, meta, content) VALUES ('home', '', '')");
$db->do("INSERT INTO ${pages}_book (call, cdate, read, notify) VALUES ('{}', datetime(), 0, 0)");
is($db->selectrow_array("SELECT COUNT(*) FROM ${pages}_book WHERE read = 0 AND notify = 0"),
	1, 'booking can be read by the dashboard and notifier');
$db->disconnect;

open my $cron, '>', '.crontab' or die $!;
print $cron "# custom schedule 50%\n";
close $cron;
is(system('bash', 'utils/setconf.sh'), 0, 'rerun from project root');
open $cron, '<', '.crontab' or die $!;
is(<$cron>, "# custom schedule 50%\n", 'existing schedule is preserved');
close $cron;
ok(!-e 'site.env', 'rerun uses the same configuration directory');
chdir $cwd or die $!;
done_testing();
