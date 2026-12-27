use Mojo::Base -strict;
use Mojo::File qw(tempdir);
use Test::More;
use Test::Mojo;

my $dir = tempdir;
my $t = Test::Mojo->new('Sitegen' => {
	mode => 'testing', secrets => 'editor-test',
	login => 'dev', pass => 'dev',
	dsn => 'dbi:SQLite:dbname=:memory:', prefix => 'site_', sitename => 'test',
	downloads => "$dir/", update => "$dir/update", log_upd => $dir->child('update.log')->touch,
});
my $db = $t->app->dbh;
$db->execute('CREATE TABLE site_test (url TEXT, meta TEXT, content TEXT)');
$db->execute('CREATE TABLE site_test_book (id INTEGER, read INTEGER)');

$t->get_ok('/admin/editor/')->status_is(302)->header_is(location => '/admin/');
$t->post_ok('/admin/' => form => {login => 'dev', pass => 'dev'})->status_is(302);

for my $query ('', '?url=', '?url=%20%20&export=1') {
	my @warnings;
	{
		local $SIG{__WARN__} = sub { push @warnings, @_ };
		$t->get_ok("/admin/editor/$query")
			->status_is(302)
			->header_is(location => '/admin/dashboard/');
	}
	is_deeply(\@warnings, [], 'No warnings for a missing or blank page URL');
	$t->get_ok('/admin/dashboard/')->status_is(200)
		->text_like('.alert-warning' => qr/select a page/i);
}

# A nonempty URL can be false in Perl.
$db->insert({url => '0', meta => 'template:simple', content => 'text:Example'}, table => 'site_test');
$t->get_ok('/admin/editor/?url=0')->status_is(200)
	->element_exists('input[name=url][value="0"]');
$t->get_ok('/admin/editor/?url=0&export=1')->status_is(200)
	->content_like(qr/^0\ttemplate:simple\ttext:Example/);

done_testing();
