<?php

namespace App\Models\Concerns;

use Illuminate\Database\Eloquent\Builder;

/**
 * Searching for columns that are encrypted at rest.
 *
 * Every encryption uses a random IV, so SQL LIKE can never match the stored
 * value. These scopes decrypt the rows already selected by the query and
 * narrow it to the matching ids, which keeps ordering and pagination in SQL.
 *
 * Apply them after the ownership and visibility constraints, so that only the
 * rows the user may see are decrypted.
 */
trait SearchesEncryptedColumns
{
    /**
     * Keep rows where any of the columns contains the term (case-insensitive).
     */
    public function scopeWhereContains(Builder $query, string $term, array $columns): Builder
    {
        $term = mb_strtolower(trim($term));

        return $term === ''
            ? $query
            : $this->scopeWhereDecrypted($query, $columns, fn (string $value) => str_contains($value, $term));
    }

    /**
     * Keep rows where any of the columns ends with one of the suffixes (case-insensitive).
     */
    public function scopeWhereEndsWith(Builder $query, array $suffixes, array $columns): Builder
    {
        return $this->scopeWhereDecrypted($query, $columns, fn (string $value) => collect($suffixes)
            ->contains(fn ($suffix) => str_ends_with($value, mb_strtolower($suffix))));
    }

    /**
     * Keep rows where the lower-cased, decrypted value of any column passes the test.
     */
    public function scopeWhereDecrypted(Builder $query, array $columns, callable $matches): Builder
    {
        $key = $this->getKeyName();
        $rows = (clone $query)
            ->setEagerLoads([])
            ->reorder()
            ->select([$key, ...$columns])
            ->lazyById(500, $key);

        $ids = [];
        foreach ($rows as $row) {
            foreach ($columns as $column) {
                if ($matches(mb_strtolower((string) $row->{$column}))) {
                    $ids[] = $row->getKey();
                    break;
                }
            }
        }

        return $query->whereIntegerInRaw($this->getQualifiedKeyName(), $ids);
    }
}
