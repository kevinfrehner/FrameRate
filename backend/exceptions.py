"""Errors that the CLI and future API can safely present to users."""

import logging
import re

logger = logging.getLogger(__name__)


class ApplicationError(Exception):
    """Base class for expected application failures."""


class NotFound(ApplicationError):
    """The requested record does not exist."""


class DatabaseError(ApplicationError):
    """A database operation failed."""


class DatabaseUnavailable(DatabaseError):
    """The database could not be reached or the session was lost."""


class DuplicateRecord(DatabaseError):
    """A unique key is already in use."""


class RelationshipError(DatabaseError):
    """A foreign key prevents this change."""


class InvalidRecord(DatabaseError):
    """A value violates the table's requirements."""


def translate_error(error, stage):
    """Map MySQL codes to stable messages without exposing SQL or data."""
    code = error.errno
    if code == 1062:
        # Match only the final key name. The duplicate value may be private.
        key = re.search(r"for key 'users\.(username|email)'$", error.msg or "")
        if key and key[1] == "username":
            return DuplicateRecord("That username is already taken.")
        if key:
            return DuplicateRecord("That email is already registered.")
        return DuplicateRecord("A record with that unique value already exists.")
    if code == 1451:
        return RelationshipError("Other records still reference this item.")
    if code == 1452:
        return RelationshipError("A required related record does not exist.")
    if code in (1048, 1264, 1292, 1366, 1406, 3819):
        return InvalidRecord("A value is missing, too long, or outside the allowed range.")

    logger.error("MySQL %s failed (code=%s, SQLSTATE=%s)", stage, code, error.sqlstate)
    if stage == "commit":
        return DatabaseError("Could not confirm the save. Check your changes before retrying.")
    if code in (1044, 1045, 1049, 1142):
        return DatabaseError("Check the configured database, account and permissions.")
    if stage == "connect" or code in (2002, 2003, 2005, 2006, 2013, 2055):
        return DatabaseUnavailable("Database unavailable. Check the MySQL server and connection.")
    return DatabaseError("The database operation failed. Check the application log.")
