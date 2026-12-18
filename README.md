# Практика №5. SysPulse

Проект для Linux x86-64 с зарегистрированным self-hosted раннером, Bash, curl, dpkg-deb и доступом к Docker. Версия берётся из main.go. Статический бинарник не требует libc6.

## Подготовка Nexus 3
В изолированной учебной сети выполните на сервере с Docker

    docker run -d --name nexus -p 8081:8081 -v nexus-data:/nexus-data sonatype/nexus3:latest

После запуска прочитайте начальный пароль командой docker exec nexus cat /nexus-data/admin.password. Войдите как admin на http://АДРЕС:8081 и смените пароль.

В Administration → Repositories создайте apt (hosted) с именем syspulse, Distribution stable, Deployment policy Allow redeploy. Компонент main. Если требуется Signing key, создайте отдельный учебный ключ на доверенной машине

    gpg --quick-generate-key "SysPulse Lab <lab@example.org>" rsa3072 sign 1y
    gpg --armor --export-secret-keys lab@example.org

Вставьте секретный ключ и его пароль только в настройки подписи Nexus. Не сохраняйте их в Git. Дайте роли deployer привилегии nx-repository-view-apt-syspulse-{browse,read,add,edit} (четыре отдельных права), назначьте её пользователю публикации. Для проверки включите анонимное чтение этого репозитория с правами browse и read. HTTP и trusted=yes допустимы только в изолированной лаборатории, проверка подписи отключена.

## Запуск
В GitHub → Settings → Secrets and variables → Actions задайте NEXUS_HOST (DNS или IP без схемы и порта, доступный из контейнера, не localhost), NEXUS_USER и NEXUS_PASSWORD. Разместите содержимое архива, включая .github, в корне репозитория. Отправьте изменения в release. Повторный запуск доступен через Re-run all jobs.

## Проверка
В Actions просмотрите вывод dpkg -I, список файлов и apt-cache policy. В Nexus → Browse → syspulse проверьте пакет и индексы stable/main. В новом ubuntu:22.04 workflow устанавливает точную версию через APT, сверяет SHA-256 бинарника и ожидает строку syspulse 1.2.0. Пакет хранится в артефакте syspulse-deb семь дней. Для сдачи приложите логи двух успешных запусков и снимок Nexus.

