import io
import os
from unittest import mock
import unittest
import urllib.error

import assert_test_database as guard


class DatabaseGuardTest(unittest.TestCase):
    def test_rejects_missing_explicit_database_before_http(self):
        with mock.patch.dict(os.environ, {'MYSQL_DATABASE': ''}), \
             mock.patch('urllib.request.urlopen') as open_url:
            with self.assertRaises(SystemExit):
                guard.main()
            open_url.assert_not_called()

    def test_rejects_backend_using_main_database_before_sql(self):
        response = io.BytesIO(b'{"data":{"dependencies":{"mysql":{"database":"ai_pharmacy"}}}}')
        with mock.patch.dict(os.environ, {'MYSQL_DATABASE': 'ai_pharmacy_test', 'API': 'http://127.0.0.1:8081'}), \
             mock.patch('urllib.request.urlopen', return_value=response), \
             mock.patch('subprocess.run') as sql:
            with self.assertRaises(SystemExit):
                guard.main()
            sql.assert_not_called()


if __name__ == '__main__':
    unittest.main()
